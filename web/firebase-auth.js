/* StreamVerse — Firebase Authentication (Google) + Cloud Firestore profile shim.
 * String-only API the Flutter app calls via JS interop:
 *   window.fbaSupported()    -> bool
 *   window.fbaCurrentUser()  -> string  (JSON user, or '')
 *   window.fbaWaitForUser()  -> Promise<string>  (resolves after first auth-state event; also finishes a pending redirect sign-in)
 *   window.fbaSignInGoogle() -> Promise<string>  (JSON {uid,name,email,photo,idToken} | 'REDIRECT' | 'ERR:<code>')
 *   window.fbaSignOut()      -> Promise<string>  ('' | 'ERR:<msg>')
 *
 * Sign-in strategy (keeps the chooser inside the app, avoids needless full-page redirects):
 *   1) try signInWithPopup (Google account chooser as a popup — the default)
 *   2) if the popup is blocked / unsupported (common on installed PWAs & some mobile
 *      browsers) fall back to signInWithRedirect, completed via getRedirectResult on return.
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
  var ready = false, currentUserJson = '', redirectChecked = false;
  var waiters = [];

  function userJson(u) {
    return u ? JSON.stringify({ uid: u.uid, name: u.displayName || '', email: u.email || '', photo: u.photoURL || '' }) : '';
  }

  // Same as userJson but also includes the *Firebase* ID token (aud = this
  // Firebase project), which our /api/supabase-link endpoint verifies. The
  // Google OAuth credential's idToken has a different audience and must not be
  // used for that bridge.
  async function userJsonWithToken(u) {
    if (!u) return '';
    var o = { uid: u.uid, name: u.displayName || '', email: u.email || '', photo: u.photoURL || '' };
    try { o.idToken = await u.getIdToken(); } catch (e) { o.idToken = ''; }
    return JSON.stringify(o);
  }

  function init() {
    if (app) return;
    if (!window.firebase || !firebase.auth) return;
    app = (firebase.apps && firebase.apps.length) ? firebase.app() : firebase.initializeApp(firebaseConfig);
    auth = firebase.auth();
    try { db = firebase.firestore(); } catch (e) { db = null; }
    try { auth.setPersistence(firebase.auth.Auth.Persistence.LOCAL); } catch (e) { /* default */ }

    auth.onAuthStateChanged(function (u) {
      function finish(j) {
        currentUserJson = j;
        ready = true;
        var w = waiters.splice(0);
        for (var i = 0; i < w.length; i++) w[i](currentUserJson);
      }
      // Resolve waiters with the token-enriched JSON (falls back to the plain
      // profile if the token fetch fails, so we never hang).
      userJsonWithToken(u).then(finish, function () { finish(userJson(u)); });
    });

    // Finish a sign-in that used the redirect fallback.
    auth.getRedirectResult().then(function (res) {
      redirectChecked = true;
      if (res && res.user) writeProfile(res.user);
    }).catch(function () { redirectChecked = true; });
  }

  function newProvider() {
    var p = new firebase.auth.GoogleAuthProvider();
    p.setCustomParameters({ prompt: 'select_account' });
    return p;
  }

  async function writeProfile(u) {
    if (!db || !u) return;
    try {
      var ref = db.collection('users').doc(u.uid);
      var snap = await ref.get();
      var data = {
        uid: u.uid, name: u.displayName || '', email: u.email || '',
        photo: u.photoURL || '', provider: 'google',
        updatedAt: firebase.firestore.FieldValue.serverTimestamp(),
      };
      if (!snap.exists) data.createdAt = firebase.firestore.FieldValue.serverTimestamp();
      await ref.set(data, { merge: true }); // doc id = uid => no duplicate profiles
    } catch (e) { /* non-fatal */ }
  }

  function isStandalonePWA() {
    return (window.matchMedia && window.matchMedia('(display-mode: standalone)').matches) ||
      window.navigator.standalone === true;
  }

  window.fbaSupported = function () { return !!(window.firebase && firebase.auth); };
  window.fbaCurrentUser = function () { init(); return currentUserJson; };
  window.fbaWaitForUser = function () {
    init();
    return new Promise(function (resolve) {
      if (ready) resolve(currentUserJson);
      else waiters.push(resolve);
    });
  };

  window.fbaSignInGoogle = async function () {
    try {
      init();
      if (!auth) return 'ERR:no-firebase';

      // Installed PWAs frequently block popups — go straight to redirect there.
      if (isStandalonePWA()) {
        await auth.signInWithRedirect(newProvider());
        return 'REDIRECT';
      }

      try {
        var result = await auth.signInWithPopup(newProvider());
        var u = result.user;
        await writeProfile(u);
        // Return the Firebase ID token (verified by /api/supabase-link), not the
        // Google OAuth credential token (different audience).
        return await userJsonWithToken(u);
      } catch (e) {
        var code = (e && e.code) || '';
        var popupFailed = [
          'auth/popup-blocked',
          'auth/popup-closed-by-user',
          'auth/cancelled-popup-request',
          'auth/operation-not-supported-in-this-environment',
          'auth/web-storage-unsupported',
        ].indexOf(code) !== -1;
        if (popupFailed && code !== 'auth/popup-closed-by-user') {
          // Mobile / PWA / blocked-popup fallback — full-page redirect to Google.
          await auth.signInWithRedirect(newProvider());
          return 'REDIRECT';
        }
        return 'ERR:' + (code || (e && e.message) || e);
      }
    } catch (e) {
      return 'ERR:' + (e && e.code ? e.code : (e && e.message ? e.message : e));
    }
  };

  window.fbaSignOut = async function () {
    try { init(); if (auth) await auth.signOut(); return ''; }
    catch (e) { return 'ERR:' + (e && e.message ? e.message : e); }
  };
})();
