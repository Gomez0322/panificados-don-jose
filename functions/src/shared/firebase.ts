import { getApps, initializeApp } from "firebase-admin/app";
import { Firestore, getFirestore } from "firebase-admin/firestore";

if (!getApps().some((app) => app.name === "[DEFAULT]")) initializeApp();

/** Instancia única de Firestore (Admin SDK) compartida por todos los módulos. */
export const db: Firestore = getFirestore();
