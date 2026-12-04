// Minimal Vercel AI Gateway example using the AI SDK.
//
// A plain "creator/model" string makes the AI SDK route the call through AI Gateway.
// It reads the key from the AI_GATEWAY_API_KEY environment variable, which `npm start`
// loads from the git-ignored ../../.env.local (never commit that file).
import { generateText } from 'ai';

const { text } = await generateText({
  model: 'google/gemini-2.5-flash-lite',
  prompt: 'Invent a new holiday and describe its traditions.',
});

console.log(text);
