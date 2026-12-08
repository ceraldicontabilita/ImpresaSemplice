package com.ceraldi.cassa;

import android.app.Activity;
import android.app.AlertDialog;
import android.content.Intent;
import android.content.SharedPreferences;
import android.graphics.Color;
import android.graphics.Typeface;
import android.net.Uri;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.text.InputType;
import android.view.Gravity;
import android.view.View;
import android.widget.Button;
import android.widget.EditText;
import android.widget.LinearLayout;
import android.widget.ScrollView;
import android.widget.TextView;

import org.json.JSONArray;
import org.json.JSONObject;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.ConnectException;
import java.net.HttpURLConnection;
import java.net.Inet4Address;
import java.net.InetAddress;
import java.net.InetSocketAddress;
import java.net.NetworkInterface;
import java.net.NoRouteToHostException;
import java.net.Socket;
import java.net.SocketTimeoutException;
import java.net.URL;
import java.net.URLEncoder;
import java.security.SecureRandom;
import java.security.cert.X509Certificate;
import java.text.Collator;
import java.text.Normalizer;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Date;
import java.util.Enumeration;
import java.util.List;
import java.util.Locale;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import javax.net.ssl.HttpsURLConnection;
import javax.net.ssl.SSLContext;
import javax.net.ssl.SSLException;
import javax.net.ssl.SSLSocketFactory;
import javax.net.ssl.TrustManager;
import javax.net.ssl.X509TrustManager;

/**
 * Cassa Ceraldi 4.4: conto NON FISCALE sulla Epson TM-T20III di rete.
 * Prova in ordine ePOS HTTPS, ePOS HTTP e porta 9100 (ESC/POS), ricorda la via che funziona
 * e sa cercare la stampante nella rete del tablet se l'IP condiviso non risponde.
 */
public class CassaActivity extends Activity {
  static final String DB = "https://qswbzkfyphpzivjogthe.supabase.co/rest/v1/rpc/cassa_dipendente_leggi";
  static final String CHIAVE = "sb_publishable_8HozqKCYGdsUh2ai1Euk8g_QvlqG2ir";
  static final String SITO = "https://impresasemplice.onrender.com/cassa-dipendente.html#";
  // La TM-T20III serve ePOS-Print sulle porte 8008 (HTTP) e 8043 (HTTPS); la porta 80 ospita solo EpsonNet Config.
  static final String[] VIE = {"ePOS HTTP 8008", "ePOS HTTPS 8043", "ePOS HTTP", "ePOS HTTPS", "porta 9100"};
  static final String[] COLORI = {"#267548", "#009b83", "#c96d13", "#13a7bd", "#987638", "#745699"};

  static class Voce { String nome; int prezzo, quantita; Voce(String n, int p, int q) { nome = n; prezzo = p; quantita = q; } }
  static class Esito extends Exception { Esito(String m) { super(m); } }

  final Handler ui = new Handler(Looper.getMainLooper());
  SharedPreferences pref;
  LinearLayout grid, righe;
  TextView totale, stato, stampanteInfo;
  EditText link;
  Button bStampa;
  JSONArray catalogo = new JSONArray();
  final ArrayList<Voce> conto = new ArrayList<>();
  String token = "", ipCondiviso = "", dispositivo = "local_printer";
  volatile boolean occupato = false;
  boolean daBrowser = false;

  // ── Interfaccia ──
  int dp(int v) { return Math.round(v * getResources().getDisplayMetrics().density); }
  TextView testo(String s, int size, boolean grassetto) {
    TextView v = new TextView(this); v.setText(s); v.setTextSize(size); v.setTextColor(Color.parseColor("#1f2a24"));
    v.setPadding(dp(8), dp(6), dp(8), dp(6)); if (grassetto) v.setTypeface(Typeface.DEFAULT_BOLD); return v;
  }
  Button bottone(String s, String colore, Runnable f) {
    Button b = new Button(this); b.setText(s); b.setAllCaps(false); b.setTextSize(17); b.setMinHeight(dp(56));
    if (colore != null) { b.setBackgroundColor(Color.parseColor(colore)); b.setTextColor(Color.WHITE); }
    b.setOnClickListener(v -> f.run()); return b;
  }
  LinearLayout fila() { LinearLayout l = new LinearLayout(this); l.setOrientation(LinearLayout.HORIZONTAL); return l; }
  LinearLayout.LayoutParams peso(float w) { LinearLayout.LayoutParams p = new LinearLayout.LayoutParams(0, -2, w); p.setMargins(dp(3), dp(3), dp(3), dp(3)); return p; }
  void messaggio(String s) { ui.post(() -> { stato.setText(s); stato.setVisibility(s.isEmpty() ? View.GONE : View.VISIBLE); }); }
  String euro(int c) { return String.format(Locale.ITALY, "%.2f €", c / 100.0); }

  LinearLayout rigaLink;
  int colonne() { android.util.DisplayMetrics m = getResources().getDisplayMetrics(); return m.widthPixels > m.heightPixels ? 4 : 3; }

  @Override public void onCreate(Bundle b) {
    super.onCreate(b);
    pref = getSharedPreferences("cassa", 0);
    LinearLayout root = new LinearLayout(this); root.setOrientation(LinearLayout.VERTICAL);
    root.setBackgroundColor(Color.parseColor("#fffbe0")); root.setPadding(dp(6), dp(6), dp(6), dp(6));
    setContentView(root);

    // Testata: titolo, Nuovo conto e STAMPA sempre a portata di dito.
    LinearLayout testa = fila(); testa.setGravity(Gravity.CENTER_VERTICAL);
    testa.addView(testo("CERALDI · Cassa", 17, true), peso(1.4f));
    testa.addView(bottone("Nuovo conto", null, () -> { conto.clear(); aggiorna(); }), peso(1));
    bStampa = bottone("STAMPA", "#1d6b73", () -> stampa(false)); bStampa.setTextSize(21); testa.addView(bStampa, peso(1.3f));
    root.addView(testa);

    stato = testo("", 14, false); stato.setTextIsSelectable(true); stato.setBackgroundColor(Color.parseColor("#f1eecb")); stato.setVisibility(View.GONE);
    root.addView(stato);

    // Corpo come la cassa web: prodotti a sinistra, a destra il TOTALE sempre in vista e il conto.
    LinearLayout corpo = fila(); root.addView(corpo, new LinearLayout.LayoutParams(-1, 0, 1));
    // Nessuno scorrimento: le righe di tasti si dividono l'altezza disponibile, così entrano tutti.
    grid = new LinearLayout(this); grid.setOrientation(LinearLayout.VERTICAL);
    corpo.addView(grid, new LinearLayout.LayoutParams(0, -1, 3));
    LinearLayout lato = new LinearLayout(this); lato.setOrientation(LinearLayout.VERTICAL); lato.setPadding(dp(6), 0, 0, 0);
    corpo.addView(lato, new LinearLayout.LayoutParams(0, -1, 2));
    totale = testo("TOTALE\n0,00 €", 30, true); totale.setGravity(Gravity.END); totale.setBackgroundColor(Color.parseColor("#1d6b73")); totale.setTextColor(Color.WHITE);
    totale.setPadding(dp(10), dp(8), dp(10), dp(8)); lato.addView(totale);
    lato.addView(testo("Conto · NON FISCALE\ntocca una riga per togliere 1", 13, true));
    ScrollView scConto = new ScrollView(this); righe = new LinearLayout(this); righe.setOrientation(LinearLayout.VERTICAL); scConto.addView(righe);
    scConto.setBackgroundColor(Color.WHITE);
    lato.addView(scConto, new LinearLayout.LayoutParams(-1, 0, 1));

    // Piede: stampante, prova, ricerca e link (il link si nasconde quando la cassa è aperta).
    LinearLayout piede = fila(); piede.setGravity(Gravity.CENTER_VERTICAL);
    stampanteInfo = testo("", 12, false); piede.addView(stampanteInfo, peso(2));
    piede.addView(piccolo("Prova", () -> stampa(true)), peso(0.8f));
    piede.addView(piccolo("Cerca stampante", this::cerca), peso(1.2f));
    piede.addView(piccolo("Link", () -> rigaLink.setVisibility(rigaLink.getVisibility() == View.VISIBLE ? View.GONE : View.VISIBLE)), peso(0.7f));
    root.addView(piede);
    rigaLink = fila();
    link = new EditText(this); link.setHint("Incolla il link della cassa condivisa"); link.setSingleLine(); link.setTextSize(14);
    link.setText(pref.getString("link", "")); rigaLink.addView(link, peso(3));
    rigaLink.addView(bottone("Apri cassa", null, () -> apri(link.getText().toString(), false)), peso(1));
    root.addView(rigaLink);
    rigaLink.setVisibility(link.length() > 0 ? View.GONE : View.VISIBLE);

    aggiornaInfo();
    if (!(b == null && gestisci(getIntent())) && link.length() > 0) apri(link.getText().toString(), false);
  }

  Button piccolo(String s, Runnable f) { Button x = bottone(s, null, f); x.setTextSize(13); x.setMinHeight(dp(40)); x.setMinimumHeight(dp(40)); x.setPadding(dp(4), 0, dp(4), 0); return x; }

  @Override public void onConfigurationChanged(android.content.res.Configuration c) { super.onConfigurationChanged(c); if (catalogo.length() > 0) mostra(); }

  @Override protected void onNewIntent(Intent intent) { super.onNewIntent(intent); setIntent(intent); gestisci(intent); }

  void aggiornaInfo() {
    String locale = pref.getString("ip_locale", "");
    String via = pref.getString("via", "");
    String s = "Stampante: " + (locale.isEmpty() ? (ipCondiviso.isEmpty() ? "da configurare" : ipCondiviso + " (condivisa)") : locale + " (trovata su questo tablet)")
        + (via.isEmpty() ? "" : " · via " + via) + " · app 4.4";
    ui.post(() -> stampanteInfo.setText(s));
  }

  void aggiorna() {
    righe.removeAllViews(); int somma = 0;
    for (int i = 0; i < conto.size(); i++) {
      Voce v = conto.get(i); somma += v.prezzo * v.quantita;
      TextView r = testo(v.quantita + " × " + v.nome + "\n" + v.quantita + " × " + euro(v.prezzo) + " = " + euro(v.prezzo * v.quantita), 16, false);
      r.setBackgroundColor(Color.parseColor(i % 2 == 0 ? "#ffffff" : "#f6f3dc"));
      final int k = i; r.setOnClickListener(x -> { Voce w = conto.get(k); if (--w.quantita <= 0) conto.remove(k); aggiorna(); });
      righe.addView(r);
    }
    if (conto.isEmpty()) righe.addView(testo("Tocca un prodotto per aggiungerlo: il totale si aggiorna qui sopra.", 15, false));
    totale.setText("TOTALE\n" + euro(somma));
    bStampa.setText(somma > 0 ? "STAMPA " + euro(somma) : "STAMPA");
    bStampa.setEnabled(!conto.isEmpty() && !occupato);
  }

  void aggiungi(String nome, int prezzo) {
    for (Voce v : conto) if (v.nome.equals(nome) && v.prezzo == prezzo) { if (v.quantita < 999) v.quantita++; aggiorna(); return; }
    conto.add(new Voce(nome, prezzo, 1)); aggiorna();
  }

  static boolean libero(String nome) { return nome.trim().equalsIgnoreCase("Pasticceria a peso"); }

  void mostra() {
    if (catalogo.length() > 0 && rigaLink != null) rigaLink.setVisibility(View.GONE);
    grid.removeAllViews();
    ArrayList<JSONObject> prodotti = new ArrayList<>();
    for (int i = 0; i < catalogo.length(); i++) if (catalogo.optJSONObject(i) != null) prodotti.add(catalogo.optJSONObject(i));
    final Collator ordine = Collator.getInstance(Locale.ITALY);
    // Ordine per prezzo, a parità per nome; l'importo libero va in fondo.
    Collections.sort(prodotti, (a, b) -> {
      boolean la = libero(a.optString("nome")), lb = libero(b.optString("nome"));
      if (la != lb) return la ? 1 : -1;
      int n = Integer.compare(a.optInt("centesimi"), b.optInt("centesimi"));
      return n != 0 ? n : ordine.compare(a.optString("nome"), b.optString("nome"));
    });
    LinearLayout f = null; final int COLONNE = colonne();
    for (int i = 0; i < prodotti.size(); i++) {
      JSONObject p = prodotti.get(i); final String nome = p.optString("nome"); final int prezzo = p.optInt("centesimi");
      final boolean libero = libero(nome);
      if (i % COLONNE == 0) { f = fila(); grid.addView(f, new LinearLayout.LayoutParams(-1, 0, 1)); }
      Button t = bottone((libero ? "Importo libero" : euro(prezzo)) + "\n" + nome, null, () -> { if (libero) chiedi(nome); else aggiungi(nome, prezzo); });
      String colore = p.optString("colore"); boolean ok = false; for (String c : COLORI) ok |= c.equals(colore);
      t.setBackgroundColor(Color.parseColor(ok ? colore : COLORI[i % COLORI.length])); t.setTextColor(Color.WHITE); t.setTextSize(prodotti.size() > 24 ? 13 : 15); t.setMinHeight(0); t.setMinimumHeight(0); t.setPadding(dp(2), 0, dp(2), 0);
      LinearLayout.LayoutParams pt = new LinearLayout.LayoutParams(0, -1, 1); pt.setMargins(dp(2), dp(2), dp(2), dp(2)); f.addView(t, pt);
    }
    if (prodotti.size() % COLONNE != 0 && f != null) for (int i = prodotti.size() % COLONNE; i < COLONNE; i++) f.addView(new View(this), new LinearLayout.LayoutParams(0, -1, 1));
    aggiorna();
  }

  void chiedi(String nome) {
    EditText in = new EditText(this); in.setInputType(InputType.TYPE_CLASS_NUMBER | InputType.TYPE_NUMBER_FLAG_DECIMAL); in.setHint("es. 12,50"); in.setTextSize(24);
    new AlertDialog.Builder(this).setTitle(nome).setView(in).setNegativeButton("Annulla", null).setPositiveButton("Aggiungi", (d, w) -> {
      String s = in.getText().toString().trim().replace(',', '.');
      if (!s.matches("[0-9]{1,4}(\\.[0-9]{1,2})?") || Double.parseDouble(s) <= 0) { messaggio("Importo non valido."); return; }
      aggiungi(nome, (int) Math.round(Double.parseDouble(s) * 100));
    }).show();
  }

  // ── Link condiviso e catalogo ──
  boolean gestisci(Intent intent) {
    Uri uri = intent == null ? null : intent.getData();
    if (uri == null) return false;
    try {
      if (!"ceraldiscassa".equals(uri.getScheme()) || !"print".equals(uri.getHost())) throw new Esito("comando sconosciuto");
      JSONObject ordine = new JSONObject(uri.getQueryParameter("data"));
      String t = ordine.getString("token"); if (!t.matches("[a-f0-9]{64}")) throw new Esito("link non valido");
      JSONArray v = ordine.getJSONArray("righe"); if (v.length() < 1 || v.length() > 100) throw new Esito("conto non valido");
      ArrayList<Voce> nuove = new ArrayList<>();
      for (int i = 0; i < v.length(); i++) {
        JSONObject r = v.getJSONObject(i); String nome = r.getString("nome"); int prezzo = r.getInt("centesimi"), q = r.getInt("quantita");
        if (nome.length() > 60 || prezzo < 1 || q < 1 || q > 999) throw new Esito("riga non valida");
        nuove.add(new Voce(nome, prezzo, q));
      }
      boolean prova = ordine.optBoolean("prova", false);
      daBrowser = true;
      conto.clear(); conto.addAll(nuove);
      apri(SITO + t, true);
      if (prova) { conto.clear(); aggiorna(); stampa(true); } else { aggiorna(); stampa(false); }
    } catch (Exception e) { messaggio("Comando dalla pagina non valido: " + e.getMessage()); }
    return true;
  }

  JSONObject leggi() throws Exception {
    HttpURLConnection c = (HttpURLConnection) new URL(DB).openConnection();
    c.setRequestMethod("POST"); c.setDoOutput(true); c.setConnectTimeout(7000); c.setReadTimeout(7000);
    c.setRequestProperty("apikey", CHIAVE); c.setRequestProperty("Content-Type", "application/json");
    try (OutputStream o = c.getOutputStream()) { o.write(new JSONObject().put("p_token", token).toString().getBytes("UTF-8")); }
    int s = c.getResponseCode();
    if (s != 200) throw new Esito(s >= 500 ? "servizio temporaneamente non disponibile" : "link scaduto o revocato");
    JSONObject d = new JSONObject(leggiTutto(c.getInputStream(), 1 << 20));
    ipCondiviso = d.optString("ip", ""); String dev = d.optString("dispositivo", "");
    if (!dev.isEmpty()) dispositivo = dev;
    pref.edit().putString("ip", ipCondiviso).putString("dispositivo", dispositivo).putString("catalogo", d.optJSONArray("tasti") == null ? "[]" : d.getJSONArray("tasti").toString()).apply();
    aggiornaInfo();
    return d;
  }

  void apri(String s, boolean soloToken) {
    s = s.trim(); String t = s.contains("#") ? s.substring(s.lastIndexOf('#') + 1) : s;
    if (!t.matches("[a-f0-9]{64}")) { messaggio("Incolla il link completo della cassa condivisa."); return; }
    token = t; pref.edit().putString("link", SITO + t).apply(); link.setText(SITO + t);
    ipCondiviso = pref.getString("ip", ""); dispositivo = pref.getString("dispositivo", "local_printer");
    try { catalogo = new JSONArray(pref.getString("catalogo", "[]")); mostra(); } catch (Exception ignorato) { catalogo = new JSONArray(); }
    if (soloToken) return;
    messaggio("Caricamento prodotti…");
    new Thread(() -> {
      try { JSONObject d = leggi(); catalogo = d.optJSONArray("tasti") == null ? new JSONArray() : d.getJSONArray("tasti"); ui.post(this::mostra); messaggio("Cassa pronta."); }
      catch (Exception e) { messaggio("Prodotti non aggiornati: " + spiega(e) + (catalogo.length() > 0 ? ". Uso l'ultimo elenco salvato." : "")); }
    }).start();
  }

  // ── Stampa ──
  void stampa(boolean prova) {
    if (occupato) return;
    if (!prova && conto.isEmpty()) { messaggio("Aggiungi un prodotto."); return; }
    occupato = true; aggiorna();
    final ArrayList<Voce> copia = new ArrayList<>(conto);
    messaggio(prova ? "Prova stampante in corso…" : "Invio del conto alla stampante…");
    new Thread(() -> {
      StringBuilder diario = new StringBuilder();
      try {
        if (!token.isEmpty()) {
          try { leggi(); } catch (Esito e) { throw e; } catch (Exception e) { diario.append("• Internet: ").append(spiega(e)).append(" (uso l'ultima stampante nota)\n"); }
        }
        String ip = pref.getString("ip_locale", ""); if (ip.isEmpty()) ip = ipCondiviso;
        if (!ip.matches("\\d{1,3}(\\.\\d{1,3}){3}")) throw new Esito("stampante non configurata. Premi «Cerca stampante».");
        String via = invia(ip, copia, prova, diario);
        pref.edit().putString("via", via).apply(); aggiornaInfo();
        messaggio((prova ? "Prova riuscita" : "Conto inviato alla stampante") + " · " + ip + " via " + via + ".");
        if (daBrowser && !prova) ui.postDelayed(() -> { daBrowser = false; conto.clear(); aggiorna(); moveTaskToBack(true); }, 1800);
      } catch (Exception e) {
        messaggio("STAMPA NON RIUSCITA: " + spiega(e) + "\n" + diario
            + "Prima di riprovare controlla se lo scontrino è già uscito. Se la stampante non risponde premi «Cerca stampante».");
      } finally { occupato = false; ui.post(this::aggiorna); }
    }).start();
  }

  /** Prova le vie in ordine, partendo da quella che ha funzionato l'ultima volta. Restituisce la via riuscita. */
  String invia(String ip, ArrayList<Voce> voci, boolean prova, StringBuilder diario) throws Exception {
    ArrayList<String> vie = new ArrayList<>(); String ultima = pref.getString("via", "");
    if (!ultima.isEmpty()) vie.add(ultima);
    for (String v : VIE) if (!vie.contains(v)) vie.add(v);
    vie.retainAll(java.util.Arrays.asList(VIE));
    for (String via : vie) {
      try {
        if (via.equals("porta 9100")) { inviaRaw(ip, escPos(voci, prova, ip)); }
        else {
          boolean https = via.startsWith("ePOS HTTPS"); int porta = via.endsWith(" 8008") ? 8008 : via.endsWith(" 8043") ? 8043 : https ? 443 : 80; String xml = epos(voci, prova, ip);
          try { inviaEpos(ip, https, porta, dispositivo, xml); }
          catch (Esito e) {
            if (!"DeviceNotFound".equals(e.getMessage()) || dispositivo.equals("local_printer")) throw e;
            diario.append("• ").append(via).append(": ID «").append(dispositivo).append("» non trovato, provo «local_printer»\n");
            inviaEpos(ip, https, porta, "local_printer", xml);
          }
        }
        diario.append("• ").append(via).append(": OK\n");
        return via;
      } catch (Exception e) { diario.append("• ").append(via).append(": ").append(spiega(e)).append('\n'); }
    }
    throw new Esito("la stampante " + ip + " non ha accettato il conto da nessuna via");
  }

  static String spiega(Exception e) {
    if (e instanceof Esito) {
      String m = e.getMessage();
      switch (m) {
        case "DeviceNotFound": return "risponde ma l'ID dispositivo ePOS non esiste";
        case "EPTR_COVER_OPEN": return "coperchio aperto";
        case "EPTR_REC_EMPTY": return "carta finita";
        case "EPTR_CUTTER": return "taglierina bloccata";
        case "EX_DEVICE_BUSY": return "stampante occupata, riprova tra poco";
        case "EX_TIMEOUT": return "la stampante non ha finito in tempo";
        default: return m;
      }
    }
    if (e instanceof ConnectException) return "porta chiusa (connessione rifiutata)";
    if (e instanceof SocketTimeoutException) return "nessuna risposta (spenta o IP sbagliato?)";
    if (e instanceof NoRouteToHostException) return "IP non raggiungibile: il tablet è nella stessa rete wifi?";
    if (e instanceof SSLException) return "errore del certificato HTTPS";
    if (e instanceof java.net.UnknownHostException) return "internet assente";
    return e.getClass().getSimpleName() + (e.getMessage() == null ? "" : ": " + e.getMessage());
  }

  static String leggiTutto(InputStream in, int max) throws IOException {
    ByteArrayOutputStream o = new ByteArrayOutputStream(); byte[] buf = new byte[4096]; int n;
    try (InputStream i = in) { while ((n = i.read(buf)) != -1 && o.size() < max) o.write(buf, 0, n); }
    return o.toString("UTF-8");
  }

  static SSLSocketFactory fiduciaLocale() throws Exception {
    // La TM-T20III usa un certificato autofirmato: si accetta solo per l'IP privato della stampante.
    SSLContext c = SSLContext.getInstance("TLS");
    c.init(null, new TrustManager[]{new X509TrustManager() {
      public void checkClientTrusted(X509Certificate[] x, String a) {}
      public void checkServerTrusted(X509Certificate[] x, String a) {}
      public X509Certificate[] getAcceptedIssuers() { return new X509Certificate[0]; }
    }}, new SecureRandom());
    return c.getSocketFactory();
  }

  static boolean ipPrivato(String ip) {
    return ip.matches("10\\.\\d+\\.\\d+\\.\\d+|192\\.168\\.\\d+\\.\\d+|172\\.(1[6-9]|2\\d|3[01])\\.\\d+\\.\\d+");
  }

  static void inviaEpos(String ip, boolean https, int porta, String dev, String xml) throws Exception {
    if (!ipPrivato(ip)) throw new Esito("IP non di rete locale");
    if (!dev.matches("[A-Za-z0-9_.-]{1,60}")) throw new Esito("ID dispositivo non valido");
    URL url = new URL((https ? "https://" : "http://") + ip + ":" + porta + "/cgi-bin/epos/service.cgi?devid=" + URLEncoder.encode(dev, "UTF-8") + "&timeout=10000");
    HttpURLConnection c = (HttpURLConnection) url.openConnection();
    if (c instanceof HttpsURLConnection) { ((HttpsURLConnection) c).setSSLSocketFactory(fiduciaLocale()); ((HttpsURLConnection) c).setHostnameVerifier((h, s) -> h.equals(ip)); }
    c.setRequestMethod("POST"); c.setDoOutput(true); c.setConnectTimeout(4000); c.setReadTimeout(13000);
    c.setRequestProperty("Content-Type", "text/xml; charset=utf-8"); c.setRequestProperty("SOAPAction", "\"\"");
    try {
      byte[] dati = xml.getBytes("UTF-8"); c.setFixedLengthStreamingMode(dati.length);
      try (OutputStream o = c.getOutputStream()) { o.write(dati); }
      int s = c.getResponseCode();
      if (s == 404) throw new Esito("su questa porta non c'è il servizio ePOS (HTTP 404)");
      if (s != 200) throw new Esito("risposta HTTP " + s);
      String r = leggiTutto(c.getInputStream(), 65536);
      if (r.matches("(?s).*<[^>]*response\\b[^>]*success=\"true\".*")) return;
      java.util.regex.Matcher m = java.util.regex.Pattern.compile("code=\"([^\"]*)\"").matcher(r);
      throw new Esito(m.find() && !m.group(1).isEmpty() ? m.group(1) : "comando rifiutato");
    } finally { c.disconnect(); }
  }

  static void inviaRaw(String ip, byte[] dati) throws Exception {
    if (!ipPrivato(ip)) throw new Esito("IP non di rete locale");
    try (Socket s = new Socket()) {
      s.connect(new InetSocketAddress(ip, 9100), 4000); s.setSoTimeout(2500);
      OutputStream o = s.getOutputStream(); o.write(dati); o.write(new byte[]{0x10, 0x04, 0x01}); o.flush();
      try { if (s.getInputStream().read() < 0) throw new Esito("collegamento chiuso dalla stampante"); }
      catch (SocketTimeoutException nessunaRisposta) { /* Alcune stampanti non rispondono allo stato: i dati sono comunque partiti. */ }
    }
  }

  // ── Testo dello scontrino ──
  static String ascii(String s) {
    return Normalizer.normalize(s, Normalizer.Form.NFD).replaceAll("[\\u0300-\\u036f]", "").replace('’', '\'').replace("€", "EUR").replaceAll("[^\\x20-\\x7E]", " ");
  }
  static String soldi(int c) { return String.format(Locale.ITALY, "%.2f EUR", c / 100.0); }
  static String xml(String s) { return ascii(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;"); }
  static String ora() { return new SimpleDateFormat("dd/MM/yyyy HH:mm", Locale.ITALY).format(new Date()); }
  static List<String> spezza(String s, int max) {
    ArrayList<String> out = new ArrayList<>(); String n = ascii(s).trim();
    while (n.length() > max) { int t = n.lastIndexOf(' ', max); if (t < 1) t = max; out.add(n.substring(0, t)); n = n.substring(t).trim(); }
    out.add(n); return out;
  }
  static int somma(List<Voce> v) { int s = 0; for (Voce r : v) s += r.prezzo * r.quantita; return s; }

  static String epos(List<Voce> v, boolean prova, String ip) {
    StringBuilder x = new StringBuilder("<?xml version=\"1.0\" encoding=\"utf-8\"?><s:Envelope xmlns:s=\"http://schemas.xmlsoap.org/soap/envelope/\"><s:Body><epos-print xmlns=\"http://www.epson-pos.com/schemas/2011/03/epos-print\">");
    x.append("<text align=\"center\" width=\"2\" height=\"2\" em=\"true\">CERALDI&#10;</text><text width=\"1\" height=\"1\" em=\"false\">Cassa pasticceria&#10;CONTO NON FISCALE&#10;").append(xml(ora())).append("&#10;</text>");
    x.append("<text align=\"left\">------------------------------------------&#10;</text>");
    if (prova) x.append("<text em=\"true\">PROVA STAMPANTE OK&#10;</text><text em=\"false\">").append(xml(ip)).append(" - ePOS&#10;</text>");
    for (Voce r : v) {
      for (String riga : spezza(r.nome, 42)) x.append("<text em=\"true\">").append(xml(riga)).append("&#10;</text>");
      x.append("<text em=\"false\">").append(xml(r.quantita + " x " + soldi(r.prezzo) + " = " + soldi(r.prezzo * r.quantita))).append("&#10;</text>");
    }
    x.append("<text>------------------------------------------&#10;</text>");
    if (!prova) x.append("<text align=\"center\" em=\"true\">TOTALE&#10;</text><text width=\"2\" height=\"2\">").append(xml(soldi(somma(v)))).append("&#10;</text>");
    x.append("<feed line=\"3\"/><cut type=\"feed\"/></epos-print></s:Body></s:Envelope>");
    return x.toString();
  }

  static byte[] escPos(List<Voce> v, boolean prova, String ip) throws IOException {
    ByteArrayOutputStream o = new ByteArrayOutputStream();
    byte[] init = {0x1B, 0x40}, centro = {0x1B, 0x61, 1}, sinistra = {0x1B, 0x61, 0}, doppio = {0x1D, 0x21, 0x11}, normale = {0x1D, 0x21, 0x00}, gOn = {0x1B, 0x45, 1}, gOff = {0x1B, 0x45, 0};
    o.write(init); o.write(centro); o.write(doppio); o.write(gOn); o.write("CERALDI\n".getBytes("US-ASCII")); o.write(normale); o.write(gOff);
    o.write(("Cassa pasticceria\nCONTO NON FISCALE\n" + ora() + "\n").getBytes("US-ASCII"));
    o.write(sinistra); o.write("------------------------------------------\n".getBytes("US-ASCII"));
    if (prova) o.write(("PROVA STAMPANTE OK\n" + ip + " - porta 9100\n").getBytes("US-ASCII"));
    for (Voce r : v) {
      o.write(gOn); for (String riga : spezza(r.nome, 42)) o.write((riga + "\n").getBytes("US-ASCII")); o.write(gOff);
      o.write((ascii(r.quantita + " x " + soldi(r.prezzo) + " = " + soldi(r.prezzo * r.quantita)) + "\n").getBytes("US-ASCII"));
    }
    o.write("------------------------------------------\n".getBytes("US-ASCII"));
    if (!prova) { o.write(centro); o.write(gOn); o.write("TOTALE\n".getBytes("US-ASCII")); o.write(doppio); o.write((soldi(somma(v)) + "\n").getBytes("US-ASCII")); o.write(normale); o.write(gOff); }
    o.write(new byte[]{0x1B, 0x64, 4, 0x1D, 0x56, 66, 0});
    return o.toByteArray();
  }

  // ── Ricerca della stampante nella rete del tablet ──
  static String ipTablet() {
    try {
      for (Enumeration<NetworkInterface> e = NetworkInterface.getNetworkInterfaces(); e.hasMoreElements(); ) {
        NetworkInterface n = e.nextElement(); if (!n.isUp() || n.isLoopback()) continue;
        for (Enumeration<InetAddress> a = n.getInetAddresses(); a.hasMoreElements(); ) {
          InetAddress i = a.nextElement(); if (i instanceof Inet4Address && ipPrivato(i.getHostAddress())) return i.getHostAddress();
        }
      }
    } catch (Exception ignorato) { }
    return "";
  }

  static boolean aperta(String ip, int porta, int ms) {
    try (Socket s = new Socket()) { s.connect(new InetSocketAddress(ip, porta), ms); return true; } catch (Exception e) { return false; }
  }

  static boolean pareEpson(String ip, boolean https) {
    try {
      HttpURLConnection c = (HttpURLConnection) new URL((https ? "https://" : "http://") + ip + "/").openConnection();
      if (c instanceof HttpsURLConnection) { ((HttpsURLConnection) c).setSSLSocketFactory(fiduciaLocale()); ((HttpsURLConnection) c).setHostnameVerifier((h, s) -> true); }
      c.setConnectTimeout(1500); c.setReadTimeout(2000); c.setInstanceFollowRedirects(true);
      int s = c.getResponseCode(); InputStream in = s >= 400 ? c.getErrorStream() : c.getInputStream();
      String corpo = in == null ? "" : leggiTutto(in, 16384); String server = String.valueOf(c.getHeaderField("Server"));
      return (corpo + server).toUpperCase(Locale.ROOT).matches("(?s).*(EPSON|TM-T20|EPOS).*");
    } catch (Exception e) { return false; }
  }

  void cerca() {
    if (occupato) return;
    String mio = ipTablet();
    if (mio.isEmpty()) { messaggio("Il tablet non è collegato a una rete wifi locale."); return; }
    occupato = true; aggiorna();
    final String base = mio.substring(0, mio.lastIndexOf('.') + 1);
    messaggio("Cerco la stampante nella rete " + base + "x (tablet " + mio + "): circa 15 secondi…");
    new Thread(() -> {
      final List<String> trovati = Collections.synchronizedList(new ArrayList<>());
      ExecutorService pool = Executors.newFixedThreadPool(64);
      for (int i = 1; i < 255; i++) {
        final String ip = base + i; if (ip.equals(mio)) continue;
        pool.execute(() -> {
          boolean p9100 = aperta(ip, 9100, 500), p443 = aperta(ip, 443, 500), p80 = aperta(ip, 80, 500), p8008 = aperta(ip, 8008, 400) || aperta(ip, 8043, 400);
          if (!p9100 && !p443 && !p80 && !p8008) return;
          boolean epson = (p80 && pareEpson(ip, false)) || (p443 && pareEpson(ip, true));
          if (!epson && !p9100 && !p8008) return; // un router o un PC qualsiasi non interessa
          String porte = (p443 ? " 443" : "") + (p80 ? " 80" : "") + (p9100 ? " 9100" : "") + (p8008 ? " 8008/8043" : "");
          trovati.add((epson ? "0" : "1") + ip + "|" + (epson ? "EPSON · " : "") + "porte" + porte);
        });
      }
      pool.shutdown();
      try { pool.awaitTermination(40, TimeUnit.SECONDS); } catch (InterruptedException ignorato) { }
      ArrayList<String> elenco = new ArrayList<>(trovati); Collections.sort(elenco);
      ui.post(() -> { occupato = false; aggiorna(); scegli(elenco, base); });
    }).start();
  }

  void scegli(ArrayList<String> elenco, String base) {
    ArrayList<String> voci = new ArrayList<>(), ips = new ArrayList<>();
    for (String e : elenco) { String[] p = e.substring(1).split("\\|"); ips.add(p[0]); voci.add(p[0] + (p[0].equals(ipCondiviso) ? " (IP condiviso)" : "") + "\n" + p[1]); }
    voci.add("Scrivi l'IP a mano…"); ips.add("manuale");
    voci.add("Usa l'IP condiviso dal titolare" + (ipCondiviso.isEmpty() ? "" : " (" + ipCondiviso + ")")); ips.add("condiviso");
    messaggio(elenco.isEmpty() ? "Nessuna stampante trovata nella rete " + base + "x. Controlla che la stampante sia accesa e collegata alla stessa rete del tablet (cavo di rete o wifi)."
        : "Trovati " + elenco.size() + " dispositivi. Scegli la stampante: farò subito una prova.");
    new AlertDialog.Builder(this).setTitle("Scegli la stampante").setItems(voci.toArray(new String[0]), (d, i) -> {
      String scelta = ips.get(i);
      if (scelta.equals("manuale")) { manuale(); return; }
      pref.edit().putString("ip_locale", scelta.equals("condiviso") ? "" : scelta).putString("via", "").apply();
      aggiornaInfo(); stampa(true);
    }).setNegativeButton("Chiudi", null).show();
  }

  void manuale() {
    EditText in = new EditText(this); in.setHint("192.168.1.x"); in.setInputType(InputType.TYPE_CLASS_TEXT); in.setText(pref.getString("ip_locale", ipCondiviso));
    new AlertDialog.Builder(this).setTitle("IP della stampante").setMessage("Lo trovi sul foglio che la stampante stampa tenendo premuto FEED all'accensione.").setView(in)
        .setNegativeButton("Annulla", null).setPositiveButton("Salva e prova", (d, w) -> {
          String ip = in.getText().toString().trim();
          if (!ipPrivato(ip)) { messaggio("Scrivi un IP di rete locale, per esempio 192.168.1.66."); return; }
          pref.edit().putString("ip_locale", ip).putString("via", "").apply(); aggiornaInfo(); stampa(true);
        }).show();
  }
}
