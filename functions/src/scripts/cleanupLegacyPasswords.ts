import { initializeApp } from "firebase-admin/app";
import { FieldValue, getFirestore } from "firebase-admin/firestore";

const projectArgument = process.argv.find((argument) =>
  argument.startsWith("--project="),
);
const projectId = projectArgument?.slice("--project=".length);
const apply = process.argv.includes("--apply");

if (!projectId) {
  throw new Error("Indicá explícitamente el proyecto con --project=<project-id>.");
}
if (apply && process.env.CONFIRM_FIREBASE_PROJECT_ID !== projectId) {
  throw new Error(
    "Para aplicar cambios, CONFIRM_FIREBASE_PROJECT_ID debe coincidir con el proyecto indicado.",
  );
}

initializeApp({ projectId });
const firestore = getFirestore();

async function cleanupCollection(collectionName: string): Promise<void> {
  const references = await firestore.collection(collectionName).listDocuments();
  console.log(
    `${collectionName}: ${references.length} documentos ${apply ? "a procesar" : "en modo de prueba"}.`,
  );

  if (!apply) return;
  for (let offset = 0; offset < references.length; offset += 400) {
    const batch = firestore.batch();
    for (const reference of references.slice(offset, offset + 400)) {
      batch.update(reference, { passwordHash: FieldValue.delete() });
    }
    await batch.commit();
  }
}

async function main(): Promise<void> {
  await cleanupCollection("usuarios");
  await cleanupCollection("clientes");
  console.log(apply ? "Limpieza completada." : "No se modificaron datos.");
}

void main();
