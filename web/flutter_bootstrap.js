{{flutter_js}}
{{flutter_build_config}}

const bootMessage = document.getElementById('boot-message');
const bootStatus = document.getElementById('boot-status');
function reportStartupFailure(error) {
  if (bootMessage) bootMessage.textContent = 'Unable to load CampusFix. Please reload. Details: ' + String(error?.message || error);
}
window.addEventListener('error', event => reportStartupFailure(event.error || event.message));
const bootTimer = setTimeout(() => {
  if (bootMessage) bootMessage.textContent = 'CampusFix is taking longer to load. Check your Wi-Fi connection and reload this page.';
}, 30000);
_flutter.loader.load({
  onEntrypointLoaded: async engineInitializer => {
    try {
      const appRunner = await engineInitializer.initializeEngine();
      await appRunner.runApp();
      clearTimeout(bootTimer);
      bootStatus?.remove();
    } catch (error) {
      clearTimeout(bootTimer);
      reportStartupFailure(error);
    }
  },
}).catch(error => {
  clearTimeout(bootTimer);
  reportStartupFailure(error);
});
