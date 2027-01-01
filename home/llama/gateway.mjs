// one address for llama-server and radiance. both want the whole graphics card, so a request for
// a model of one makes the other let go of it first.

import { execFile } from 'node:child_process';
import { once } from 'node:events';
import http from 'node:http';
import { setTimeout as sleep } from 'node:timers/promises';
import { promisify } from 'node:util';

const run = promisify(execFile);
const llama = { host: '127.0.0.1', port: 8082 };
const radiance = { socketPath: `${process.env.XDG_RUNTIME_DIR}/radiance/api.sock` };
const fastest = {
  id: 'fastest-qwen4-35b',
  tags: ['fastest', 'uncensored'],
  architecture: { input_modalities: ['text', 'image'] },
  meta: { n_ctx: 262144 },
};
const idleLimit = 5 * 60 * 1000;

// replies that are still being written. a switch waits for them.
const replies = new Set();
let isRunning = false;
let idle;
let turn = Promise.resolve();

function ask(server, { method = 'GET', url, headers }, body) {
  return new Promise((resolve, reject) => {
    http.request({ ...server, method, path: url, headers }, resolve).on('error', reject).end(body);
  });
}

async function read(message) {
  return JSON.parse(Buffer.concat(await message.toArray()).toString() || '{}');
}

async function llamaModels(url = '/v1/models') {
  return (await read(await ask(llama, { url }))).data;
}

async function stop() {
  clearTimeout(idle);
  if (isRunning) {
    await Promise.all(replies);
    await run('systemctl', ['--user', 'stop', 'radiance']);
    isRunning = false;
  }
}

async function start() {
  clearTimeout(idle);
  if (isRunning) {
    return;
  }
  await Promise.all(replies);
  for (const { id, status } of await llamaModels()) {
    if (status.value !== 'unloaded') {
      const headers = { 'Content-Type': 'application/json' };
      const request = { method: 'POST', url: '/models/unload', headers };
      (await ask(llama, request, JSON.stringify({ model: id }))).resume();
    }
  }
  await run('systemctl', ['--user', 'restart', 'radiance']);
  for (;;) {
    try {
      const health = await ask(radiance, { url: '/health' });
      health.resume();
      if (health.statusCode === 200) {
        isRunning = true;
        return;
      }
    } catch {
      // the socket is only there once it's up. when it never comes up, this says so and throws.
      await run('systemctl', ['--user', 'is-active', 'radiance']);
    }
    await sleep(500);
  }
}

async function list(request, response) {
  const status = { value: isRunning ? 'loaded' : 'unloaded' };
  const data = [{ ...fastest, status }, ...(await llamaModels(request.url))];
  response.setHeader('Content-Type', 'application/json');
  response.end(JSON.stringify({ object: 'list', data }));
}

async function forward(request, response) {
  const body = Buffer.concat(await request.toArray());
  const isForRadiance = request.method === 'POST' && JSON.parse(body).model === fastest.id;
  if (request.url === '/models/unload' && isForRadiance) {
    await stop();
    response.end('{"success":true}');
    return;
  }

  // one switch at a time, or two requests could each stop what the other just started.
  if (request.method === 'POST') {
    const closed = once(response, 'close').finally(() => replies.delete(closed));
    turn = turn
      .catch(() => {})
      .then(isForRadiance ? start : stop)
      .then(() => replies.add(closed));
    await turn;
  }
  const answer = await ask(isForRadiance ? radiance : llama, request, body);
  response.writeHead(answer.statusCode, answer.headers);
  answer.pipe(response);
  response.on('close', () => {
    answer.destroy();
    if (isForRadiance) {
      clearTimeout(idle);
      idle = setTimeout(stop, idleLimit);
    }
  });
}

http
  .createServer(async (request, response) => {
    try {
      const isList = request.method === 'GET' && request.url.startsWith('/v1/models');
      await (isList ? list : forward)(request, response);
    } catch (error) {
      response.statusCode = 502;
      response.end(JSON.stringify({ error: { message: error.message } }));
    }
  })
  .listen(8081, '127.0.0.1');
