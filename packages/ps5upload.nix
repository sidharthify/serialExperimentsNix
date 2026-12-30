{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  wrapGAppsHook3,
  alsa-lib,
  dbus,
  glib-networking,
  gst_all_1,
  libayatana-appindicator,
  webkitgtk_4_1,
}:

stdenv.mkDerivation (finalAttrs: {
  pname = "ps5upload";
  version = "14.0.20";

  src = fetchurl {
    url = "https://github.com/phantomptr/ps5upload/releases/download/v${finalAttrs.version}/PS5Upload-${finalAttrs.version}-linux-x64.deb";
    hash = "sha256-9VjRGLWrp8sQ2+uVetNM+aa5WZy+tKvyvZ7NfxUQvK4=";
  };

  nativeBuildInputs = [
    dpkg
    autoPatchelfHook
    wrapGAppsHook3
  ];

  buildInputs = [
    alsa-lib
    dbus
    glib-networking
    gst_all_1.gstreamer
    gst_all_1.gst-plugins-base
    gst_all_1.gst-plugins-good
    gst_all_1.gst-plugins-bad
    gst_all_1.gst-libav
    webkitgtk_4_1
  ];

  runtimeDependencies = [ libayatana-appindicator ];

  dontStrip = true;

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp -r usr/{bin,lib,share} $out
    runHook postInstall
  '';

  meta = {
    description = "Companion app for uploading to and managing a jailbroken PS5";
    homepage = "https://github.com/phantomptr/ps5upload";
    license = with lib.licenses; [ gpl3Only unfree ];
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "ps5upload-desktop";
  };
})
