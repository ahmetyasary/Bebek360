// Storage kuralları (storage.rules) — emülatör testleri.
// Üyelik Firestore'dan okunur, bu yüzden iki emülatör birlikte çalışır.
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import { doc, setDoc } from 'firebase/firestore';
import { deleteObject, getBytes, ref, uploadBytes } from 'firebase/storage';

let env;
const PATH = 'families/fam1/babies/nil/moments/a.jpg';
const jpeg = { contentType: 'image/jpeg' };
const small = new Uint8Array(1024);

const storage = (uid) => env.authenticatedContext(uid).storage();

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-bebek360',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8') },
    storage: { rules: readFileSync('../../storage.rules', 'utf8') },
  });
});
after(() => env.cleanup());

beforeEach(async () => {
  await env.clearFirestore();
  await env.clearStorage();
  await env.withSecurityRulesDisabled(async (ctx) => {
    await setDoc(doc(ctx.firestore(), 'families', 'fam1'), {
      createdBy: 'anne',
      memberIds: ['anne'],
      members: {},
    });
  });
});

describe('aile fotoğrafları', () => {
  test('üye fotoğraf yükler ve okur', async () => {
    const r = ref(storage('anne'), PATH);
    await assertSucceeds(uploadBytes(r, small, jpeg));
    await assertSucceeds(getBytes(r));
  });

  test('üye olmayan yükleyemez, okuyamaz, silemez', async () => {
    await assertFails(uploadBytes(ref(storage('baska'), PATH), small, jpeg));
    await assertSucceeds(uploadBytes(ref(storage('anne'), PATH), small, jpeg));
    await assertFails(getBytes(ref(storage('baska'), PATH)));
    await assertFails(deleteObject(ref(storage('baska'), PATH)));
  });

  test('girişsiz erişim yok', async () => {
    const r = ref(env.unauthenticatedContext().storage(), PATH);
    await assertFails(uploadBytes(r, small, jpeg));
  });

  test('yalnızca resim, 10 MB altı', async () => {
    const r = ref(storage('anne'), PATH);
    await assertFails(uploadBytes(r, small, { contentType: 'application/pdf' }));
    await assertFails(uploadBytes(r, new Uint8Array(10 * 1024 * 1024), jpeg));
  });

  test('aile dışı yollar kapalı', async () => {
    await assertFails(uploadBytes(ref(storage('anne'), 'users/anne/a.jpg'), small, jpeg));
  });
});
