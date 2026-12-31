{ lib, ... }:

let
  addon = slug: {
    installation_mode = "force_installed";
    install_url = "https://addons.mozilla.org/firefox/downloads/latest/${slug}/latest.xpi";
  };

  firefoxPolicies = {
    DisableTelemetry = true;
    DisableFirefoxStudies = true;
    DisablePocket = true;
    DisableFeedbackCommands = true;
    EnableTrackingProtection = {
      Value = true;
      Locked = true;
      Cryptomining = true;
      Fingerprinting = true;
      EmailTracking = true;
    };

    ExtensionSettings = lib.mapAttrs (_: addon) {
      "{1af1a448-95f4-46c6-b093-078ea1023f81}" = "bring-back-twitter";
      "{74145f27-f039-47ce-a470-a662b129930a}" = "clearurls";
      "{c3c10168-4186-445c-9c5b-63f12b8e2c87}" = "cookie-editor";
      "addon@darkreader.org" = "darkreader";
      "leechblockng@proginosko.com" = "leechblock-ng";
      "{762f9885-5a13-4abd-9c77-433dcd38b8fd}" = "return-youtube-dislikes";
      "{7a7a4a92-a2a0-41d1-9fd7-1e92480d612d}" = "styl-us";
      "firefox@tampermonkey.net" = "tampermonkey";
      "jid1-93WyvpgvxzGATw@jetpack" = "to-google-translate";
      "uBlock0@raymondhill.net" = "ublock-origin";
      "{a6c4a591-f1b2-4f03-b3ff-767e5bedf4e7}" = "user-agent-string-switcher";
      "wayback_machine@mozilla.org" = "wayback-machine";
      "ycs-cont-public@pymaster.tw" = "ycs-youtube-comment-search";
      "sponsorBlocker@ajay.app" = "sponsorblock";
      "{8446b178-1883-4796-82d8-3e692fb64346}" = "catppuccin-mocha-mauve-git";
    };

    "3rdparty" = {
      Extensions = {
        "addon@darkreader.org" = {
          theme = {
            mode = 1;
            brightness = 100;
            contrast = 100;
            sepia = 0;
            grayscale = 0;
          };
          enabledByDefault = true;
          disabledForUrl = [
            "google.com/maps"
            "youtube.com"
            "www.youtube.com"
          ];
        };
      };
    };
  };
in
{
  programs.firefox = {
    enable = true;
    configPath = ".mozilla/firefox";
    policies = firefoxPolicies;

    profiles.default = {
      id = 0;
      isDefault = true;
      name = "default";

      extensions.force = true;

      userChrome = builtins.readFile ./userChrome.css;
      userContent = builtins.readFile ./userContent.css;

      settings = {
        "toolkit.legacyUserProfileCustomizations.stylesheets" = true;
        "browser.display.use_document_fonts" = 1;

        # hardware acceleration and webrender
        "gfx.webrender.all" = true;
        "media.ffmpeg.vaapi.enabled" = true;
        "media.hardware-video-decoding.force-enabled" = true;
        "media.rdd-ffmpeg.enabled" = true;
        "widget.dmabuf.force-enabled" = true;

        "general.smoothScroll" = true;
        "general.smoothScroll.lines.durationMaxMS" = 125;
        "general.smoothScroll.lines.durationMinMS" = 125;
        "general.smoothScroll.mouseWheel.durationMaxMS" = 200;
        "general.smoothScroll.mouseWheel.durationMinMS" = 100;
        "general.smoothScroll.other.durationMaxMS" = 125;
        "general.smoothScroll.other.durationMinMS" = 125;
        "general.smoothScroll.pages.durationMaxMS" = 125;
        "general.smoothScroll.pages.durationMinMS" = 125;
        "general.smoothScroll.pixels.durationMaxMS" = 100;
        "general.smoothScroll.pixels.durationMinMS" = 100;
        "general.smoothScroll.scrollbars.durationMaxMS" = 125;
        "general.smoothScroll.scrollbars.durationMinMS" = 125;
        "mousewheel.default.delta_multiplier_y" = 100;

        # clean home page and zero ads / sponsored content
        "browser.compactmode.show" = true;
        "browser.tabs.firefox-view" = false;
        "browser.newtabpage.activity-stream.feeds.topsites" = true;
        "browser.newtabpage.activity-stream.feeds.section.topstories" = false;
        "browser.newtabpage.activity-stream.feeds.snippets" = false;
        "browser.newtabpage.activity-stream.showSponsored" = false;
        "browser.newtabpage.activity-stream.showSponsoredTopSites" = false;
        "browser.newtabpage.activity-stream.section.highlights.includePocket" = false;
        "extensions.pocket.enabled" = false;
        "browser.urlbar.suggest.quicksuggest.sponsored" = false;
        "browser.urlbar.suggest.quicksuggest.nonsponsored" = false;
        "browser.urlbar.quicksuggest.enabled" = false;
        "browser.urlbar.sponsoredTopSites" = false;

        # tracker protection and cookie isolation (total cookie protection)
        "browser.contentblocking.category" = "strict";
        "privacy.trackingprotection.enabled" = true;
        "privacy.trackingprotection.pbmode.enabled" = true;
        "privacy.trackingprotection.socialtracking.enabled" = true;
        "privacy.trackingprotection.cryptomining.enabled" = true;
        "privacy.trackingprotection.fingerprinting.enabled" = true;
        "privacy.trackingprotection.emailtracking.enabled" = true;
        "privacy.donottrackheader.enabled" = true;
        "privacy.globalprivacycontrol.enabled" = true;
        "privacy.query_stripping.enabled" = true;
        "privacy.query_stripping.enabled.pbmode" = true;
        "privacy.bounceTrackingProtection.mode" = 1;
        "network.cookie.cookieBehavior" = 5;
        "privacy.partition.network_state" = true;
        "dom.security.https_only_mode" = true;
        "network.http.referer.XOriginTrimmingPolicy" = 2;

        # disable tracking pings and prefetching
        "browser.send_pings" = false;
        "beacon.enabled" = false;
        "dom.battery.enabled" = false;
        "network.prefetch-next" = false;
        "network.dns.disablePrefetch" = true;
        "network.http.speculative-parallel-limit" = 0;

        "toolkit.telemetry.enabled" = false;
        "toolkit.telemetry.unified" = false;
        "toolkit.telemetry.archive.enabled" = false;
        "experiments.activeExperiment" = false;
        "experiments.supported" = false;
        "network.allow-experiments" = false;
        "breakpad.reportURL" = "";
        "browser.tabs.crashReporting.sendReport" = false;
        "browser.crashReports.unsubmittedCheck.autoSubmit2" = false;

        # media compatibility (widevine drm and webrtc stay enabled)
        "media.eme.enabled" = true;
        "media.peerconnection.enabled" = true;

        # prevent gtk theme bleed-through and use clean modern native styling
        "widget.content.allow-gtk-dark-theme" = false;
        "widget.non-native-theme.enabled" = true;
        "widget.non-native-theme.scrollbar.style" = 5;
        "widget.non-native-theme.gtk.scrollbar.allow-buttons" = false;
        "widget.use-xdg-desktop-portal.file-picker" = 1;
        "widget.use-xdg-desktop-portal.mime" = 1;
        "browser.tabs.inTitlebar" = 1;
        "browser.theme.content-theme" = 0;
        "browser.theme.toolbar-theme" = 0;
        "layout.css.prefers-color-scheme.content-override" = 0;
      };
    };
  };

  xdg.mimeApps.enable = true;
  xdg.mimeApps.defaultApplications = {
    "text/html" = "firefox.desktop";
    "x-scheme-handler/http" = "firefox.desktop";
    "x-scheme-handler/https" = "firefox.desktop";
    "x-scheme-handler/about" = "firefox.desktop";
    "x-scheme-handler/unknown" = "firefox.desktop";
  };
}
