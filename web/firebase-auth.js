/* StreamVerse — Firebase Authentication (Google) + Cloud Firestore profile shim.
 * Exposes a small string-only API the Flutter app calls via JS interop:
 *   window.fbaSupported()      -> bool
 *   window.fbaCurrentUser()    -> string  (JSON user, or '')
 *   window.fbaWaitForUser()    -> Promise<string>  (resolves after first auth-state event)
 *   window.fbaSignInGoogle()   -> Promise<string>  (JSON {uid,name,email,photo,idToken} or 'ERR:<code>')
 *   window.fbaSignOut()        -> Promise<string>  ('' or 'ERR:<msg>')
 * Loaded from index.html after firebase-app/auth/firestore compat SDKs.
 */
(function () {
  var firebaseConfig = {
    apiKey: 'AIzaSyA_djF1yl5S09ZYpNoQURhRYNe5XqxBj_Y',
    authDomain: 'streamverse-dccdb.firebaseapp.com',
    projectId: 'streamverse-dccdb',
    storageBucket: 'streamverse-dccdb.firebasestorage.app',
    messagingSenderId: '75693372592',
    appId: '1:75693372592:web:662dd2bf503b50c006b775',
    measurementId: 'G-XP1VE1ZYLP',
  };

  var app = null, auth = null, db = null;
  var ready = false, currentUserJson = '';
  var waiters = [];

  function init() {
    if (app) return;
    if (!window.firebase || !firebase.auth) return;
    app = (firebase.apps && firebase.apps.length) ? firebase.app() : firebase.initializeApp(firebaseConfig);
    auth = firebase.auth();
    try { db = firebase.firestore(); } catch (e) { db = null; }
    try { auth.setPersistence(firebase.auth.Auth.Persistence.LOCAL); } catch (e) { /* default */ }
    auth.onAuthStateChanged(function (u) {
      currentUserJson = u ? JSON.stringify({
        uid: u.uid, name: u.displayName || '', email: u.email || '', photo: u.photoURL || '',
      }) : '';
      ready = true;
      var w = waiters.splice(0);
      for (var i = 0; i < w.length; i++) w[i](currentUserJson);
    });
  }

  window.fbaSupported = function () {
    return !!(window.firebase && firebase.auth);
  };

  window.fbaCurrentUser = function () { init(); return currentUserJson; };

  window.fbaWaitForUser = function () {
    init();
    return new Promise(function (resolve) {
      if (ready) resolve(currentUserJson);
      else waiters.push(resolve);
    });
  };

  async function writeProfile(u) {
    if (!db) return;
    try {
      var ref = db.collection('users').doc(u.uid);
      var snap = await ref.get();
      var data = {
        uid: u.uid,
        name: u.displayName || '',
        email: u.email || '',
        photo: u.photoURL || '',
        provider: 'google',
        updatedAt: firebase.firestore.FieldValue.serverTimestamp(),
      };
      if (!snap.exists) data.createdAt = firebase.firestore.FieldValue.serverTimestamp();
      await ref.set(data, { merge: true }); // doc id = uid => no duplicate profiles
    } catch (e) { /* Firestore not enabled yet / rules — non-fatal for auth */ }
  }

  window.fbaSignInGoogle = async function () {
    try {
      init();
      if (!auth) return 'ERR:no-firebase';
      var provider = new firebase.auth.GoogleAuthProvider();
      provider.setCustomParameters({ prompt: 'select_account' });
      var result = await auth.signInWithPopup(provider);
      var u = result.user;
      var cred = result.credential || (firebase.auth.GoogleAuthProvider.credentialFromResult
        ? firebase.auth.GoogleAuthProvider.credentialFromResult(result) : null);
      var idToken = (cred && cred.idToken) || '';
      await writeProfile(u);
      return JSON.stringify({
        uid: u.uid, name: u.displayName || '', email: u.email || '',
        photo: u.photoURL || '', idToken: idToken,
      });
    } catch (e) {
      return 'ERR:' + (e && e.code ? e.code : (e && e.message ? e.message : e));
    }
  };

  window.fbaSignOut = async function () {
    try { init(); if (auth) await auth.signOut(); return ''; }
    catch (e) { return 'ERR:' + (e && e.message ? e.message : e); }
  };
})();
