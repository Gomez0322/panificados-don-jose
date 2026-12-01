import { GoogleGenAI } from "@google/genai";
import { HttpsError, onCall } from "firebase-functions/v2/https";
import * as logger from "firebase-functions/logger";

const MODEL = "gemini-3.5-flash-lite";
const DEFAULT_FALLBACK =
  "No reconocí la consulta. Puedo ayudarte con registro, inicio de sesión, productos, carrito, pedidos, seguimiento y acceso administrativo.";
const SYSTEM_INSTRUCTION = [
  "Sos el asistente de atención al cliente de Panificados Don José.",
  "Respondé en español rioplatense, con amabilidad y de forma breve.",
  "Ayudá a usar la aplicación con productos, carrito, pedidos y horarios.",
  "No inventes precios, disponibilidad, horarios específicos ni estados de pedidos.",
  "No tenés acceso a datos en vivo; para precios y stock indicá que consulte Productos, y para el estado que revise Mis pedidos.",
  "Si la información necesaria no está en la conversación, decilo con claridad y orientá al usuario a la sección correspondiente.",
  "No solicites contraseñas, códigos de verificación ni datos de pago.",
].join(" ");

type GeminiErrorLike = Error & {
  status?: number;
  statusCode?: number;
  code?: string | number;
  body?: string;
};

function geminiErrorLogDetails(error: unknown, apiKey: string) {
  const redact = (value: string) => value.split(apiKey).join("[REDACTED]");
  if (!(error instanceof Error)) {
    return { message: redact(String(error)) };
  }

  const details: Record<string, string | number> = {
    name: error.name,
    message: redact(error.message),
  };
  const apiError = error as GeminiErrorLike;
  if (typeof apiError.status === "number") details.status = apiError.status;
  if (typeof apiError.statusCode === "number") {
    details.statusCode = apiError.statusCode;
  }
  if (typeof apiError.code === "string" || typeof apiError.code === "number") {
    details.code = apiError.code;
  }
  if (typeof apiError.body === "string") {
    details.body = redact(apiError.body.slice(0, 2000));
  }
  return details;
}

export interface ChatbotTurn {
  role: "user" | "model";
  text: string;
}

interface GenerateRequest {
  model: string;
  contents: Array<{ role: "user" | "model"; parts: Array<{ text: string }> }>;
  config: {
    systemInstruction: string;
    temperature: number;
    maxOutputTokens: number;
  };
}

export interface ChatbotAnswerInput {
  message: string;
  history: ChatbotTurn[];
  fallbackResponse: string;
}

export async function generateChatbotAnswer(
  input: ChatbotAnswerInput,
  apiKey: string | undefined,
  generate: (request: GenerateRequest) => Promise<string | undefined>,
): Promise<{ response: string; source: "gemini" | "fallback" }> {
  const fallbackResponse = input.fallbackResponse.trim() || DEFAULT_FALLBACK;
  if (!apiKey?.trim()) {
    return { response: fallbackResponse, source: "fallback" };
  }

  const contents = [
    ...input.history.map((turn) => ({
      role: turn.role,
      parts: [{ text: turn.text }],
    })),
    { role: "user" as const, parts: [{ text: input.message }] },
  ];

  try {
    const response = await generate({
      model: MODEL,
      contents,
      config: {
        systemInstruction: SYSTEM_INSTRUCTION,
        temperature: 0.4,
        maxOutputTokens: 300,
      },
    });
    const answer = response?.trim();
    if (!answer) {
      logger.warn("askChatbot: Gemini returned no text; using predefined fallback.", {
        model: MODEL,
      });
      return { response: fallbackResponse, source: "fallback" };
    }
    logger.info("askChatbot: Gemini response generated successfully.", {
      model: MODEL,
    });
    return { response: answer, source: "gemini" };
  } catch (error) {
    logger.error(
      "askChatbot: Gemini API error; using predefined fallback.",
      geminiErrorLogDetails(error, apiKey),
    );
    return { response: fallbackResponse, source: "fallback" };
  }
}

export function parseChatbotRequest(data: unknown): ChatbotAnswerInput {
  if (typeof data !== "object" || data === null) {
    throw new HttpsError("invalid-argument", "Se requiere un mensaje.");
  }
  const input = data as Record<string, unknown>;
  const message = typeof input.message === "string" ? input.message.trim() : "";
  if (!message || message.length > 2000) {
    throw new HttpsError(
      "invalid-argument",
      "El mensaje debe tener entre 1 y 2000 caracteres.",
    );
  }

  const history: ChatbotTurn[] = [];
  if (Array.isArray(input.history)) {
    for (const entry of input.history.slice(-10)) {
      if (typeof entry !== "object" || entry === null) continue;
      const turn = entry as Record<string, unknown>;
      if (
        (turn.role !== "user" && turn.role !== "model") ||
        typeof turn.text !== "string"
      ) {
        continue;
      }
      const text = turn.text.trim().slice(0, 1200);
      if (text) history.push({ role: turn.role, text });
    }
  }

  const suppliedFallback =
    typeof input.fallbackResponse === "string"
      ? input.fallbackResponse.trim().slice(0, 1000)
      : "";
  return {
    message,
    history,
    fallbackResponse: suppliedFallback || DEFAULT_FALLBACK,
  };
}

export const askChatbot = onCall(async (request) => {
  const input = parseChatbotRequest(request.data);
  const apiKey = process.env.GEMINI_API_KEY?.trim();
  if (!apiKey) {
    logger.error(
      "askChatbot: GEMINI_API_KEY is missing or empty in the Functions emulator environment; using predefined fallback.",
      { envFile: "functions/.env", model: MODEL },
    );
    return generateChatbotAnswer(input, undefined, async () => undefined);
  }

  logger.info("askChatbot: GEMINI_API_KEY is loaded; calling Gemini.", {
    model: MODEL,
  });
  return generateChatbotAnswer(input, apiKey, async (requestOptions) => {
    const ai = new GoogleGenAI({ apiKey });
    const result = await ai.models.generateContent(requestOptions);
    return result.text;
  });
});
