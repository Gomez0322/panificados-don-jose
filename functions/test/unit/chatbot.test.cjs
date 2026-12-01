const test = require("node:test");
const assert = require("node:assert/strict");
const {
  generateChatbotAnswer,
  parseChatbotRequest,
} = require("../../lib/chatbot.js");

const input = {
  message: "¿Cuánto cuesta el pan?",
  history: [{ role: "user", text: "Hola" }],
  fallbackResponse: "Consultá el catálogo para ver precios.",
};

test("uses the predefined response when the Gemini key is missing", async () => {
  let called = false;
  const result = await generateChatbotAnswer(input, undefined, async () => {
    called = true;
    return "No debería llamarse";
  });

  assert.equal(result.source, "fallback");
  assert.equal(result.response, input.fallbackResponse);
  assert.equal(called, false);
});

test("uses the predefined response when Gemini rejects the request", async () => {
  const result = await generateChatbotAnswer(input, "test-key", async () => {
    throw new Error("Gemini unavailable");
  });

  assert.equal(result.source, "fallback");
  assert.equal(result.response, input.fallbackResponse);
});

test("sends the conversation and the Don José system instructions", async () => {
  let request;
  const result = await generateChatbotAnswer(input, "test-key", async (value) => {
    request = value;
    return "Respuesta de prueba";
  });

  assert.equal(result.source, "gemini");
  assert.equal(result.response, "Respuesta de prueba");
  assert.equal(request.model, "gemini-3.5-flash-lite");
  assert.deepEqual(request.contents, [
    { role: "user", parts: [{ text: "Hola" }] },
    { role: "user", parts: [{ text: input.message }] },
  ]);
  assert.match(request.config.systemInstruction, /No inventes precios/);
});

test("limits the callable history to its 10 most recent valid turns", () => {
  const parsed = parseChatbotRequest({
    message: "pregunta",
    history: Array.from({ length: 12 }, (_, index) => ({
      role: "user",
      text: `turno-${index}`,
    })),
    fallbackResponse: "respuesta predefinida",
  });

  assert.equal(parsed.history.length, 10);
  assert.equal(parsed.history[0].text, "turno-2");
  assert.equal(parsed.history[9].text, "turno-11");
});
