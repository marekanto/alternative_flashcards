import { App } from "@capacitor/app";
import { Capacitor } from "@capacitor/core";

window.AltCardsNativeAuth = Object.freeze({
  App,
  isNative: () => Capacitor.isNativePlatform(),
});
