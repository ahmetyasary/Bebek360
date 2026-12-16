// Firestore kuralları (firestore.rules) — emülatör testleri.
// Çalıştırma: cd test/rules && npm test
import { readFileSync } from 'node:fs';
import { after, before, beforeEach, describe, test } from 'node:test';
import {
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from '@firebase/rules-unit-testing';
import {
  arrayUnion,
  collection,
  deleteDoc,
  doc,
  getDoc,
  getDocs,
  query,
  serverTimestamp,
  setDoc,
  Timestamp,
  updateDoc,
  where,
  addDoc,
} from 'firebase/firestore';

const FAMILY = 'fam1';
const DAY = 24 * 60 * 60 * 1000;

let env;

const member = (role, displayName) => ({
  role,
  displayName,
  joinedAt: serverTimestamp(),
});

/** Kurallar dışında, hazır veri yazar. */
async function seed(fn) {
  await env.withSecurityRulesDisabled(async (ctx) => fn(ctx.firestore()));
}

/** anne (uid: anne) kurucu, tek üyeli aile + geçerli davet kodu. */
async function seedFamily({ inviteExpiresInMs = 7 * DAY } = {}) {
  await seed(async (db) => {
    await setDoc(doc(db, 'families', FAMILY), {
      createdBy: 'anne',
      createdAt: Timestamp.now(),
      memberIds: ['anne'],
      members: { anne: { role: 'anne', displayName: 'Ayşe', joinedAt: Timestamp.now() } },
      activeInviteCode: 'ABC234',
    });
    await setDoc(doc(db, 'invites', 'ABC234'), {
      familyId: FAMILY,
      createdBy: 'anne',
      createdAt: Timestamp.now(),
      expiresAt: Timestamp.fromMillis(Date.now() + inviteExpiresInMs),
    });
    // Başka bir aile ve ona ait davet.
    await setDoc(doc(db, 'families', 'fam2'), {
      createdBy: 'yabanci',
      memberIds: ['yabanci'],
      members: { yabanci: { role: 'anne', displayName: 'X', joinedAt: Timestamp.now() } },
    });
    await setDoc(doc(db, 'invites', 'XYZ789'), {
      familyId: 'fam2',
      createdBy: 'yabanci',
      expiresAt: Timestamp.fromMillis(Date.now() + DAY),
    });
  });
}

const as = (uid) => env.authenticatedContext(uid).firestore();
const anon = () => env.unauthenticatedContext().firestore();

/** Uygulamadaki joinWithCode ile aynı yazım. */
const join = (db, uid, code, role = 'baba', name = 'Ahmet') =>
  updateDoc(doc(db, 'families', FAMILY), {
    memberIds: arrayUnion(uid),
    [`members.${uid}`]: member(role, name),
    joinCode: code,
  });

before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-bebek360',
    firestore: { rules: readFileSync('../../firestore.rules', 'utf8') },
  });
});
after(() => env.cleanup());
beforeEach(() => env.clearFirestore());

describe('aile kurma', () => {
  test('kişi kendini tek üye olarak ekleyip aile kurabilir', async () => {
    await assertSucceeds(
      setDoc(doc(as('anne'), 'families', 'yeni'), {
        createdBy: 'anne',
        createdAt: serverTimestamp(),
        memberIds: ['anne'],
        members: { anne: member('anne', 'Ayşe') },
        activeInviteCode: null,
      }),
    );
  });

  test('başkasını da üye yazarak kuramaz', async () => {
    await assertFails(
      setDoc(doc(as('anne'), 'families', 'yeni'), {
        createdBy: 'anne',
        memberIds: ['anne', 'baba'],
        members: { anne: member('anne', 'Ayşe'), baba: member('baba', 'B') },
      }),
    );
  });

  test('createdBy başkası olamaz', async () => {
    await assertFails(
      setDoc(doc(as('anne'), 'families', 'yeni'), {
        createdBy: 'baska',
        memberIds: ['anne'],
        members: { anne: member('anne', 'Ayşe') },
      }),
    );
  });

  test('rol yalnızca anne/baba, ad boş olamaz', async () => {
    const base = { createdBy: 'anne', memberIds: ['anne'] };
    await assertFails(
      setDoc(doc(as('anne'), 'families', 'y1'), {
        ...base,
        members: { anne: member('dede', 'Ayşe') },
      }),
    );
    await assertFails(
      setDoc(doc(as('anne'), 'families', 'y2'), {
        ...base,
        members: { anne: member('anne', '') },
      }),
    );
  });

  test('girişsiz kullanıcı aile kuramaz', async () => {
    await assertFails(
      setDoc(doc(anon(), 'families', 'yeni'), {
        createdBy: 'x',
        memberIds: ['x'],
        members: {},
      }),
    );
  });
});

describe('aile okuma ve güncelleme', () => {
  beforeEach(() => seedFamily());

  test('üye okur, üye olmayan okuyamaz', async () => {
    await assertSucceeds(getDoc(doc(as('anne'), 'families', FAMILY)));
    await assertFails(getDoc(doc(as('baba'), 'families', FAMILY)));
    await assertFails(getDoc(doc(anon(), 'families', FAMILY)));
  });

  test('uygulamanın sorgusu (memberIds array-contains) geçer', async () => {
    const db = as('anne');
    const snap = await assertSucceeds(
      getDocs(query(collection(db, 'families'), where('memberIds', 'array-contains', 'anne'))),
    );
    if (snap.size !== 1) throw new Error(`1 aile beklendi, ${snap.size} geldi`);
  });

  test('tüm aileleri listelemek yasak', async () => {
    await assertFails(getDocs(collection(as('anne'), 'families')));
  });

  test('üye davet kodunu güncelleyebilir', async () => {
    await assertSucceeds(
      updateDoc(doc(as('anne'), 'families', FAMILY), { activeInviteCode: 'DEF567' }),
    );
  });

  test('üye, üye listesine dokunamaz', async () => {
    await assertFails(
      updateDoc(doc(as('anne'), 'families', FAMILY), { memberIds: arrayUnion('baska') }),
    );
    await assertFails(
      updateDoc(doc(as('anne'), 'families', FAMILY), { createdBy: 'baska' }),
    );
  });

  test('aile silinemez', async () => {
    await assertFails(deleteDoc(doc(as('anne'), 'families', FAMILY)));
  });
});

describe('davet koduyla katılma', () => {
  test('geçerli kodla katılır, sonra aileyi okuyabilir', async () => {
    await seedFamily();
    await assertSucceeds(join(as('baba'), 'baba', 'ABC234'));
    await assertSucceeds(getDoc(doc(as('baba'), 'families', FAMILY)));
  });

  test('süresi dolmuş kodla katılamaz', async () => {
    await seedFamily({ inviteExpiresInMs: -60 * 1000 });
    await assertFails(join(as('baba'), 'baba', 'ABC234'));
  });

  test('başka ailenin koduyla katılamaz', async () => {
    await seedFamily();
    await assertFails(join(as('baba'), 'baba', 'XYZ789'));
  });

  test('olmayan kodla katılamaz', async () => {
    await seedFamily();
    await assertFails(join(as('baba'), 'baba', 'QQQ999'));
  });

  test('başkasını ekleyemez', async () => {
    await seedFamily();
    await assertFails(
      updateDoc(doc(as('baba'), 'families', FAMILY), {
        memberIds: arrayUnion('baska'),
        'members.baska': member('baba', 'B'),
        joinCode: 'ABC234',
      }),
    );
  });

  test('katılırken başka alan değiştiremez', async () => {
    await seedFamily();
    await assertFails(
      updateDoc(doc(as('baba'), 'families', FAMILY), {
        memberIds: arrayUnion('baba'),
        'members.baba': member('baba', 'Ahmet'),
        joinCode: 'ABC234',
        activeInviteCode: null,
      }),
    );
  });

  test('katılırken mevcut üyenin kaydını değiştiremez', async () => {
    await seedFamily();
    await assertFails(
      updateDoc(doc(as('baba'), 'families', FAMILY), {
        memberIds: arrayUnion('baba'),
        'members.baba': member('baba', 'Ahmet'),
        'members.anne.displayName': 'Değişti',
        joinCode: 'ABC234',
      }),
    );
  });

  test('geçersiz rolle katılamaz', async () => {
    await seedFamily();
    await assertFails(join(as('baba'), 'baba', 'ABC234', 'dede'));
  });

  test('zaten üyeyken yeniden katılma yolu kullanılamaz', async () => {
    await seedFamily();
    await assertFails(join(as('anne'), 'anne', 'ABC234', 'anne', 'Ayşe'));
  });
});

describe('davet kodları', () => {
  beforeEach(() => seedFamily());

  const invite = (days) => ({
    familyId: FAMILY,
    createdBy: 'anne',
    createdAt: serverTimestamp(),
    expiresAt: Timestamp.fromMillis(Date.now() + days * DAY),
  });

  test('üye 7 günlük kod üretir', async () => {
    await assertSucceeds(setDoc(doc(as('anne'), 'invites', 'NEW234'), invite(7)));
  });

  test('8 günden uzun kod üretilemez', async () => {
    await assertFails(setDoc(doc(as('anne'), 'invites', 'NEW234'), invite(30)));
  });

  test('üye olmayan kod üretemez', async () => {
    await assertFails(
      setDoc(doc(as('baba'), 'invites', 'NEW234'), { ...invite(7), createdBy: 'baba' }),
    );
  });

  test('kodu bilen okur, ama kodlar listelenemez', async () => {
    await assertSucceeds(getDoc(doc(as('baba'), 'invites', 'ABC234')));
    await assertFails(getDocs(collection(as('baba'), 'invites')));
    await assertFails(getDoc(doc(anon(), 'invites', 'ABC234')));
  });

  test('kod güncellenemez; yalnızca aile üyesi siler', async () => {
    await assertFails(
      updateDoc(doc(as('anne'), 'invites', 'ABC234'), {
        expiresAt: Timestamp.fromMillis(Date.now() + 365 * DAY),
      }),
    );
    await assertFails(deleteDoc(doc(as('baba'), 'invites', 'ABC234')));
    await assertSucceeds(deleteDoc(doc(as('anne'), 'invites', 'ABC234')));
  });
});

describe('bebekler ve kayıtlar', () => {
  beforeEach(() => seedFamily());

  const babyPath = ['families', FAMILY, 'babies', 'nil'];
  const stamped = (uid, data) => ({
    ...data,
    createdBy: uid,
    createdByRole: 'anne',
    createdAt: serverTimestamp(),
  });

  test('üye bebek ekler, createdBy kendisi olmalı', async () => {
    await assertSucceeds(setDoc(doc(as('anne'), ...babyPath), stamped('anne', { name: 'Nil' })));
    await assertFails(
      setDoc(doc(as('anne'), 'families', FAMILY, 'babies', 'b2'), stamped('baba', { name: 'X' })),
    );
  });

  test('üye olmayan okuyamaz, yazamaz, silemez', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    await assertFails(getDoc(doc(as('baba'), ...babyPath)));
    await assertFails(
      setDoc(doc(as('baba'), 'families', FAMILY, 'babies', 'b2'), stamped('baba', { name: 'X' })),
    );
    await assertFails(deleteDoc(doc(as('baba'), ...babyPath)));
  });

  test('tekme sayımı: üye ekler, eşi katıldıktan sonra görür', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    const kicks = collection(as('anne'), ...babyPath, 'kicks');
    await assertSucceeds(
      addDoc(kicks, stamped('anne', { count: 10, startedAt: Timestamp.now() })),
    );
    await assertFails(getDocs(collection(as('baba'), ...babyPath, 'kicks')));
    await join(as('baba'), 'baba', 'ABC234');
    await assertSucceeds(getDocs(collection(as('baba'), ...babyPath, 'kicks')));
  });

  test('kasılma oturumu: annenin açtığı oturumu baba günceller', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    await join(as('baba'), 'baba', 'ABC234');
    const ref = doc(as('anne'), ...babyPath, 'contractions', 's1');
    await assertSucceeds(
      setDoc(ref, stamped('anne', { startedAt: Timestamp.now(), endedAt: null, contractions: [] })),
    );
    await assertSucceeds(
      updateDoc(doc(as('baba'), ...babyPath, 'contractions', 's1'), {
        contractions: [{ start: Timestamp.now(), end: null }],
        updatedBy: 'baba',
      }),
    );
  });

  test('emzirme zamanlayıcısı: annenin başlattığını baba durdurur', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    await join(as('baba'), 'baba', 'ABC234');
    await assertSucceeds(
      setDoc(
        doc(as('anne'), ...babyPath, 'feedings', 'f1'),
        stamped('anne', { startTime: Timestamp.now(), endTime: null, segments: [] }),
      ),
    );
    await assertSucceeds(
      updateDoc(doc(as('baba'), ...babyPath, 'feedings', 'f1'), {
        endTime: Timestamp.now(),
        updatedBy: 'baba',
      }),
    );
    await assertFails(
      updateDoc(doc(as('baba'), ...babyPath, 'feedings', 'f1'), { createdBy: 'baba' }),
    );
    await assertFails(getDoc(doc(as('baska'), ...babyPath, 'feedings', 'f1')));
  });

  test('hastane çantası ve doğum planı: eş işaretler ve düzenler', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    await join(as('baba'), 'baba', 'ABC234');
    const item = doc(as('anne'), ...babyPath, 'bagItems', 'i1');
    await assertSucceeds(setDoc(item, stamped('anne', { title: 'Kimlik', checked: false })));
    await assertSucceeds(
      updateDoc(doc(as('baba'), ...babyPath, 'bagItems', 'i1'), {
        checked: true,
        checkedByRole: 'baba',
      }),
    );
    const plan = doc(as('baba'), ...babyPath, 'plans', 'birth');
    await assertSucceeds(setDoc(plan, stamped('baba', { hospital: 'X' })));
    await assertSucceeds(
      updateDoc(doc(as('anne'), ...babyPath, 'plans', 'birth'), { hospital: 'Y' }),
    );
    await assertFails(getDoc(doc(as('baska'), ...babyPath, 'plans', 'birth')));
  });

  test('aşı dozu ve büyüme: eş düzeltir, işareti kaldırır', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    await join(as('baba'), 'baba', 'ABC234');
    const dose = doc(as('anne'), ...babyPath, 'vaccineDoses', 'bcg-1');
    await assertSucceeds(setDoc(dose, stamped('anne', { doneDate: new Date() })));
    // Eş tarihi düzeltir (createdBy korunur).
    await assertSucceeds(
      updateDoc(doc(as('baba'), ...babyPath, 'vaccineDoses', 'bcg-1'), {
        note: 'ASM',
        updatedBy: 'baba',
      }),
    );
    // Eşin üzerine yeni damga ile yazması reddedilir.
    await assertFails(
      setDoc(doc(as('baba'), ...babyPath, 'vaccineDoses', 'bcg-1'),
        stamped('baba', { doneDate: new Date() })),
    );
    await assertSucceeds(deleteDoc(doc(as('baba'), ...babyPath, 'vaccineDoses', 'bcg-1')));
    const g = doc(as('baba'), ...babyPath, 'growth', 'g1');
    await assertSucceeds(setDoc(g, stamped('baba', { weight: 4.2, date: new Date() })));
    await assertFails(getDoc(doc(as('baska'), ...babyPath, 'growth', 'g1')));
  });

  test('güncellemede createdBy değiştirilemez', async () => {
    await seed((db) => setDoc(doc(db, ...babyPath), { name: 'Nil', createdBy: 'anne' }));
    await join(as('baba'), 'baba', 'ABC234');
    await assertSucceeds(
      updateDoc(doc(as('baba'), ...babyPath), { name: 'Nil Su', updatedBy: 'baba' }),
    );
    await assertFails(updateDoc(doc(as('baba'), ...babyPath), { createdBy: 'baba' }));
  });
});

describe('eski yapı', () => {
  test('users/{uid}/... kapalı', async () => {
    await assertFails(getDoc(doc(as('anne'), 'users', 'anne')));
    await assertFails(setDoc(doc(as('anne'), 'users', 'anne', 'babies', 'b'), { a: 1 }));
  });
});
