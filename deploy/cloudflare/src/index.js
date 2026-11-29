import { Container, getContainer } from '@cloudflare/containers';
import { checkAccess } from './auth.js';

// One container runs the Node server from web/Dockerfile. It sleeps when nobody is using the site.
export class ClappinContainer extends Container {
  defaultPort = 3000;
  sleepAfter = '10m';

  constructor(ctx, env) {
    super(ctx, env);
    // The paid calls (sound check, cleanup) go to api.clappin.app, which holds the keys. No keys are needed here.
    // AZURE_SPEECH_KEY is only read if you set one on this Worker to call Azure directly.
    this.envVars = {
      CLAPPIN_API: env.CLAPPIN_API || 'https://api.clappin.app',
      AZURE_SPEECH_KEY: env.AZURE_SPEECH_KEY || '',
      AZURE_SPEECH_REGION: env.AZURE_SPEECH_REGION || 'eastus',
      ASSESS_PER_VISITOR_PER_HOUR: env.ASSESS_PER_VISITOR_PER_HOUR || '40',
      ASSESS_TOTAL_PER_DAY: env.ASSESS_TOTAL_PER_DAY || '400',
    };
  }
}

export default {
  async fetch(request, env) {
    // Ask for the site password before anything reaches the container.
    const refused = await checkAccess(request, env);
    if (refused) return refused;

    // The app keeps its limits per visitor and per day in memory, so every request goes to one container.
    return getContainer(env.CLAPPIN, 'main').fetch(request);
  },
};
