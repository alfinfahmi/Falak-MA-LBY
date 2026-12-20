"""Pemutar adzan native Android (15 Des 2026).

Laporan alfin: dari 5 waktu hanya 1 adzan yang berbunyi, dan ada suara
kresek di awal. Dulu suara adzan = suara NOTIFIKASI (channel
flutter_local_notifications). Suara notifikasi diputar oleh sistem dengan
banyak batasan (dibisukan bila notifikasi lama masih ada/di-update, dibatasi
fitur hemat baterai/"notification cooldown" pabrikan HP, dipotong saat
notifikasi disentuh, alarm tidak-tepat bisa tertunda), jadi tidak andal untuk
rekaman 2-4 menit.

Sekarang di Android:
- Aplikasi mengirim daftar jadwal (adzan + iqomah, 7 hari) lewat kanal
  "falak/adzan". Tiap jadwal punya requestCode PendingIntent sendiri (= id
  unik), disimpan di SharedPreferences "falak_adzan" agar bisa dipasang ulang
  setelah HP restart / jam diubah / aplikasi diperbarui.
- AlarmManager (tepat, allow-while-idle) -> AdzanReceiver -> AdzanService
  (foreground service jenis mediaPlayback) yang memutar file res/raw dengan
  MediaPlayer: AudioAttributes USAGE_ALARM (Keras) / USAGE_NOTIFICATION
  (Normal), volume dinaikkan perlahan (fade-in, cegah "kresek"), audio focus,
  wake lock selama diputar, release() saat selesai/dihentikan/error sehingga
  adzan berikutnya selalu memakai pemutar baru.
- Notifikasi pemutar diam (suara dari MediaPlayer), ada tombol "Hentikan";
  menggeser notifikasi juga menghentikan suara.

18 Des 2026 (v1.0.65): mode "Pengumuman" (bawaan). Jadwal boleh berisi
"ucapan" (kalimat pendek, mis. "Waktunya sholat Dzuhur"). Bila file
res/raw/<suara> ada (rekaman pengumuman, mis. pengumuman_dzuhur.mp3 di
android_adzan/), rekaman itu diputar; bila belum ada, kalimat diucapkan
dengan mesin suara (TextToSpeech) bahasa Indonesia bawaan HP. Bila HP tidak
punya suara bahasa Indonesia, diganti nada notifikasi bawaan.

Dijalankan workflow setelah tool_android/widget_android.py (MainActivity
dibuat di sana dan memanggil AdzanKanal.pasang).
"""
import pathlib
import re

PKG = "com.lflirboyo.pencari_kecamatan"
KOTLIN = pathlib.Path("android/app/src/main/kotlin/com/lflirboyo/pencari_kecamatan")
KOTLIN.mkdir(parents=True, exist_ok=True)

KODE = r'''package @@PKG@@

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import org.json.JSONObject

/**
 * Jadwal adzan/iqomah: JSON array {id, waktu (ms epoch), judul, teks,
 * suara ("adzan_3"/"iqomah"/"pengumuman_dzuhur"/"" = nada bawaan HP), keras,
 * ucapan (opsional: kalimat pengumuman; diucapkan TTS bila rekaman suara tidak ada)}.
 */
object AdzanJadwal {
    private const val PREF = "falak_adzan"
    private const val KUNCI = "jadwal"
    const val AKSI_PUTAR = "com.lflirboyo.pencari_kecamatan.ADZAN_PUTAR"

    private fun pref(c: Context): SharedPreferences = c.getSharedPreferences(PREF, Context.MODE_PRIVATE)

    fun daftar(c: Context): JSONArray = try { JSONArray(pref(c).getString(KUNCI, "[]")) } catch (e: Exception) { JSONArray() }

    fun cari(c: Context, id: Int): JSONObject? {
        val a = daftar(c)
        for (i in 0 until a.length()) { val o = a.getJSONObject(i); if (o.optInt("id") == id) return o }
        return null
    }

    private fun intent(c: Context, id: Int): PendingIntent {
        val i = Intent(c, AdzanReceiver::class.java).setAction(AKSI_PUTAR).putExtra("id", id)
        // requestCode = id jadwal: setiap waktu shalat punya PendingIntent sendiri.
        return PendingIntent.getBroadcast(c, id, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }

    /** ganti=true: daftar lama dibatalkan seluruhnya; false: ditambahkan (uji). */
    fun simpan(c: Context, json: String, ganti: Boolean) {
        val baru = JSONArray(json)
        val gabung = JSONArray()
        if (ganti) batalSemua(c) else {
            val lama = daftar(c)
            val idBaru = (0 until baru.length()).map { baru.getJSONObject(it).optInt("id") }.toSet()
            for (i in 0 until lama.length()) { val o = lama.getJSONObject(i); if (o.optInt("id") !in idBaru) gabung.put(o) }
        }
        for (i in 0 until baru.length()) gabung.put(baru.getJSONObject(i))
        pref(c).edit().putString(KUNCI, gabung.toString()).apply()
        pasangSemua(c)
    }

    fun batalSemua(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val a = daftar(c)
        for (i in 0 until a.length()) am.cancel(intent(c, a.getJSONObject(i).optInt("id")))
        pref(c).edit().putString(KUNCI, "[]").apply()
    }

    /** Pasang (ulang) semua alarm yang belum lewat; yang sudah lewat dibuang. */
    fun pasangSemua(c: Context) {
        val am = c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val now = System.currentTimeMillis()
        val a = daftar(c)
        val sisa = JSONArray()
        for (i in 0 until a.length()) {
            val o = a.getJSONObject(i)
            val t = o.optLong("waktu")
            if (t <= now - 60000L) continue
            sisa.put(o)
            val pi = intent(c, o.optInt("id"))
            try {
                if (Build.VERSION.SDK_INT >= 31 && !am.canScheduleExactAlarms()) {
                    am.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
                } else if (Build.VERSION.SDK_INT >= 23) {
                    am.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, t, pi)
                } else {
                    am.setExact(AlarmManager.RTC_WAKEUP, t, pi)
                }
            } catch (e: SecurityException) {
                am.set(AlarmManager.RTC_WAKEUP, t, pi)
            }
        }
        pref(c).edit().putString(KUNCI, sisa.toString()).apply()
    }

    fun mulai(c: Context, judul: String, teks: String, suara: String, keras: Boolean, ucapan: String = "") {
        val i = Intent(c, AdzanService::class.java).setAction(AdzanService.AKSI_MULAI)
            .putExtra("judul", judul).putExtra("teks", teks).putExtra("suara", suara).putExtra("keras", keras)
            .putExtra("ucapan", ucapan)
        if (Build.VERSION.SDK_INT >= 26) c.startForegroundService(i) else c.startService(i)
    }
}

/** Dipicu AlarmManager tepat di waktu shalat; juga memasang ulang setelah restart. */
class AdzanReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action != AdzanJadwal.AKSI_PUTAR) {
            AdzanJadwal.pasangSemua(context)
            return
        }
        val o = AdzanJadwal.cari(context, intent.getIntExtra("id", -1)) ?: return
        val judul = o.optString("judul", "Waktu shalat")
        val teks = o.optString("teks", "")
        val suara = o.optString("suara", "")
        val keras = o.optBoolean("keras", false)
        val ucapan = o.optString("ucapan", "")
        try {
            AdzanJadwal.mulai(context, judul, teks, suara, keras, ucapan)
        } catch (e: Exception) {
            // Sistem menolak layanan latar depan: tetap tampilkan notifikasi bersuara.
            AdzanService.notifCadangan(context, judul, teks, suara, keras)
        }
    }
}

class AdzanService : Service() {
    companion object {
        const val AKSI_MULAI = "com.lflirboyo.pencari_kecamatan.ADZAN_MULAI"
        const val AKSI_HENTI = "com.lflirboyo.pencari_kecamatan.ADZAN_HENTI"
        private const val CH_PUTAR = "adzan_pemutar"
        private const val NOTIF_ID = 7400

        fun bukaAplikasi(c: Context): PendingIntent? {
            val i = c.packageManager.getLaunchIntentForPackage(c.packageName) ?: return null
            return PendingIntent.getActivity(c, 7401, i, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        }

        fun adaRaw(c: Context, suara: String): Boolean =
            suara.isNotEmpty() && c.resources.getIdentifier(suara, "raw", c.packageName) != 0

        fun uriSuara(c: Context, suara: String): Uri {
            val r = if (suara.isEmpty()) 0 else c.resources.getIdentifier(suara, "raw", c.packageName)
            return if (r != 0) Uri.parse("android.resource://" + c.packageName + "/" + r)
                else RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
        }

        fun atribut(keras: Boolean): AudioAttributes = AudioAttributes.Builder()
            .setUsage(if (keras) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()

        /** Cadangan bila layanan tidak boleh dimulai: notifikasi dengan suara channel. */
        fun notifCadangan(c: Context, judul: String, teks: String, suara: String, keras: Boolean) {
            val nm = c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = "adzan_cadangan_" + (if (suara.isEmpty()) "bawaan" else suara) + (if (keras) "_keras" else "_normal")
            if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(ch) == null) {
                val k = NotificationChannel(ch, "Adzan (cadangan)", NotificationManager.IMPORTANCE_HIGH)
                k.setSound(uriSuara(c, suara), atribut(keras))
                nm.createNotificationChannel(k)
            }
            val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(c, ch) else @Suppress("DEPRECATION") Notification.Builder(c)
            b.setSmallIcon(c.applicationInfo.icon).setContentTitle(judul).setContentText(teks)
                .setCategory(Notification.CATEGORY_ALARM).setAutoCancel(true).setContentIntent(bukaAplikasi(c))
            nm.notify((System.currentTimeMillis() / 1000 % 100000).toInt() + 7500, b.build())
        }
    }

    private var pemutar: MediaPlayer? = null
    private var kunci: PowerManager.WakeLock? = null
    private var fokus: AudioFocusRequest? = null
    private var tts: TextToSpeech? = null
    private val handler = Handler(Looper.getMainLooper())

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == AKSI_HENTI) { berhenti(); return START_NOT_STICKY }
        val judul = intent?.getStringExtra("judul") ?: "Waktu shalat"
        val teks = intent?.getStringExtra("teks") ?: ""
        val suara = intent?.getStringExtra("suara") ?: ""
        val keras = intent?.getBooleanExtra("keras", false) ?: false
        val ucapan = intent?.getStringExtra("ucapan") ?: ""
        val n = notifikasi(judul, teks)
        try {
            if (Build.VERSION.SDK_INT >= 29) startForeground(NOTIF_ID, n, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            else startForeground(NOTIF_ID, n)
        } catch (e: Exception) {
            notifCadangan(this, judul, teks, suara, keras)
            stopSelf()
            return START_NOT_STICKY
        }
        // Pengumuman: rekaman bila sudah ada di res/raw, selain itu mesin suara HP.
        if (ucapan.isNotEmpty() && !adaRaw(this, suara)) bicara(ucapan, keras)
        else putar(if (ucapan.isNotEmpty() || adaRaw(this, suara)) suara else "", keras)
        return START_NOT_STICKY
    }

    private fun notifikasi(judul: String, teks: String): Notification {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(CH_PUTAR) == null) {
            val k = NotificationChannel(CH_PUTAR, "Adzan & iqomah", NotificationManager.IMPORTANCE_HIGH)
            k.description = "Notifikasi saat adzan/iqomah diputar (suara dari pemutar aplikasi)"
            k.setSound(null, null)   // suara dari MediaPlayer, bukan dari channel
            k.enableVibration(true)
            k.lockscreenVisibility = Notification.VISIBILITY_PUBLIC
            nm.createNotificationChannel(k)
        }
        val henti = PendingIntent.getService(this, 7402, Intent(this, AdzanService::class.java).setAction(AKSI_HENTI),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, CH_PUTAR) else @Suppress("DEPRECATION") Notification.Builder(this)
        b.setSmallIcon(applicationInfo.icon)
            .setContentTitle(judul)
            .setContentText(teks)
            .setStyle(Notification.BigTextStyle().bigText(teks))
            .setCategory(Notification.CATEGORY_ALARM)
            .setVisibility(Notification.VISIBILITY_PUBLIC)
            .setContentIntent(bukaAplikasi(this))
            .setDeleteIntent(henti)
            .addAction(Notification.Action.Builder(null, "Hentikan", henti).build())
        if (Build.VERSION.SDK_INT < 26) @Suppress("DEPRECATION") b.setPriority(Notification.PRIORITY_MAX)
        return b.build()
    }

    private fun lepasPemutar() {
        handler.removeCallbacksAndMessages(null)
        pemutar?.let { p -> try { if (p.isPlaying) p.stop() } catch (e: Exception) {}; try { p.reset() } catch (e: Exception) {}; p.release() }
        pemutar = null
        tts?.let { t -> try { t.stop() } catch (e: Exception) {}; try { t.shutdown() } catch (e: Exception) {} }
        tts = null
    }

    private fun mintaFokus(attr: AudioAttributes) {
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= 26) {
            fokus = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK).setAudioAttributes(attr).build()
            am.requestAudioFocus(fokus!!)
        }
        if (kunci == null) {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            kunci = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "aflak:adzan").apply { acquire(6 * 60 * 1000L) }
        }
    }

    /**
     * Ucapkan pengumuman dengan mesin suara (TextToSpeech) bahasa Indonesia.
     * Bila HP tidak punya suara Indonesia / mesin suara gagal: nada notifikasi bawaan.
     */
    private fun bicara(kalimat: String, keras: Boolean) {
        lepasPemutar()
        val attr = AudioAttributes.Builder()
            .setUsage(if (keras) AudioAttributes.USAGE_ALARM else AudioAttributes.USAGE_NOTIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
            .build()
        mintaFokus(attr)
        // Pengaman: berhenti sendiri bila mesin suara tidak pernah menjawab.
        handler.postDelayed({ berhenti() }, 45_000L)
        var mesin: TextToSpeech? = null
        mesin = TextToSpeech(this) { status ->
            handler.post {
                val t = mesin
                if (t == null || tts !== t) return@post
                val bahasa = if (status == TextToSpeech.SUCCESS) t.setLanguage(Locale("id", "ID")) else TextToSpeech.LANG_NOT_SUPPORTED
                if (bahasa == TextToSpeech.LANG_MISSING_DATA || bahasa == TextToSpeech.LANG_NOT_SUPPORTED) {
                    putar("", keras)   // tanpa suara Indonesia -> nada notifikasi bawaan
                    return@post
                }
                t.setAudioAttributes(attr)
                // Suara santri (laki-laki): pilih suara pria Google bila ada,
                // bila tidak ada suara pria, suara bawaan direndahkan.
                val pria = pilihSuaraPria(t)
                if (pria != null && t.setVoice(pria) == TextToSpeech.SUCCESS) t.setPitch(0.95f)
                else t.setPitch(0.72f)
                t.setSpeechRate(0.85f)
                t.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                    override fun onStart(utteranceId: String?) {}
                    override fun onDone(utteranceId: String?) { if (utteranceId == "aflak2") handler.postDelayed({ berhenti() }, 300) }
                    @Deprecated("Deprecated in Java")
                    override fun onError(utteranceId: String?) { handler.post { berhenti() } }
                })
                // Diucapkan dua kali dengan jeda singkat agar tidak terlewat.
                t.speak(kalimat, TextToSpeech.QUEUE_FLUSH, null, "aflak1")
                t.playSilentUtterance(700, TextToSpeech.QUEUE_ADD, "aflak_jeda")
                t.speak(kalimat, TextToSpeech.QUEUE_ADD, null, "aflak2")
            }
        }
        tts = mesin
    }

    /**
     * Suara laki-laki bahasa Indonesia (20 Des 2026, permintaan alfin: suara
     * wanita kurang elegan, ganti suara santri). Google TTS memberi 2 suara pria
     * Indonesia: id-id-x-ide & id-id-x-dfz (wanita: idc, idd, gft). Urutan:
     * suara pria terpasang di HP (offline) > suara pria daring (bila ada
     * internet) > mesin lain yang menamai suaranya "male".
     */
    private fun pilihSuaraPria(t: TextToSpeech): android.speech.tts.Voice? {
        val semua = try { t.voices } catch (e: Exception) { null } ?: return null
        val indo = semua.filter { it.locale.language == "id" || it.locale.language == "in" }
        fun pria(v: android.speech.tts.Voice): Int {
            val n = v.name.lowercase(Locale.ROOT)
            return when {
                n.contains("x-ide") -> 1
                n.contains("x-dfz") -> 2
                n.contains("female") || n.contains("wanita") -> 0
                n.contains("male") || n.contains("pria") || n.contains("laki") -> 3
                else -> 0
            }
        }
        fun terpasang(v: android.speech.tts.Voice) =
            !v.features.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED)
        val calon = indo.filter { pria(it) > 0 && terpasang(it) }
        val offline = calon.filter { !it.isNetworkConnectionRequired }.minByOrNull { pria(it) }
        if (offline != null) return offline
        return if (adaInternet()) calon.minByOrNull { pria(it) } else null
    }

    private fun adaInternet(): Boolean = try {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as android.net.ConnectivityManager
        if (Build.VERSION.SDK_INT >= 23) {
            val cap = cm.getNetworkCapabilities(cm.activeNetwork)
            cap?.hasCapability(android.net.NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
        } else {
            @Suppress("DEPRECATION")
            cm.activeNetworkInfo?.isConnected == true
        }
    } catch (e: Exception) { false }

    private fun putar(suara: String, keras: Boolean) {
        lepasPemutar()   // adzan sebelumnya (bila masih berbunyi) dilepas dulu
        val attr = atribut(keras)
        mintaFokus(attr)
        try {
            val p = MediaPlayer()
            pemutar = p
            p.setAudioAttributes(attr)
            p.setDataSource(this, uriSuara(this, suara))
            p.setVolume(0f, 0f)
            p.setOnPreparedListener { mp ->
                mp.start()
                // Volume naik perlahan 0 -> 1 dalam ~1,2 detik (cegah letupan/kresek di awal).
                var langkah = 0
                val naik = object : Runnable {
                    override fun run() {
                        langkah++
                        val v = (langkah / 12f).coerceAtMost(1f)
                        try { mp.setVolume(v, v) } catch (e: Exception) { return }
                        if (langkah < 12) handler.postDelayed(this, 100)
                    }
                }
                handler.postDelayed(naik, 100)
            }
            p.setOnCompletionListener { berhenti() }
            p.setOnErrorListener { _, _, _ -> berhenti(); true }
            p.prepareAsync()
        } catch (e: Exception) {
            berhenti()
        }
    }

    private fun berhenti() {
        lepasPemutar()
        val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
        if (Build.VERSION.SDK_INT >= 26) fokus?.let { am.abandonAudioFocusRequest(it) }
        fokus = null
        kunci?.let { if (it.isHeld) it.release() }
        kunci = null
        if (Build.VERSION.SDK_INT >= 24) stopForeground(Service.STOP_FOREGROUND_REMOVE) else @Suppress("DEPRECATION") stopForeground(true)
        stopSelf()
    }

    override fun onDestroy() {
        lepasPemutar()
        kunci?.let { if (it.isHeld) it.release() }
        super.onDestroy()
    }
}

/** Kanal Flutter "falak/adzan" (dipasang di MainActivity). */
object AdzanKanal {
    fun pasang(context: Context, messenger: BinaryMessenger) {
        MethodChannel(messenger, "falak/adzan").setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "jadwalkan" -> {
                        AdzanJadwal.simpan(context, call.argument<String>("json") ?: "[]", call.argument<Boolean>("ganti") ?: true)
                        result.success(true)
                    }
                    "batal" -> { AdzanJadwal.batalSemua(context); result.success(true) }
                    "putar" -> {
                        AdzanJadwal.mulai(context, call.argument<String>("judul") ?: "Contoh suara",
                            call.argument<String>("teks") ?: "", call.argument<String>("suara") ?: "",
                            call.argument<Boolean>("keras") ?: false, call.argument<String>("ucapan") ?: "")
                        result.success(true)
                    }
                    "berhenti" -> {
                        context.startService(Intent(context, AdzanService::class.java).setAction(AdzanService.AKSI_HENTI))
                        result.success(true)
                    }
                    "jumlah" -> result.success(AdzanJadwal.daftar(context).length())
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                result.error("adzan", e.toString(), null)
            }
        }
    }
}
'''

(KOTLIN / "Adzan.kt").write_text(KODE.replace("@@PKG@@", PKG))

# ---- AndroidManifest: izin + receiver + service ----
p = pathlib.Path("android/app/src/main/AndroidManifest.xml")
teks = p.read_text()
izin = ""
for nama in ("FOREGROUND_SERVICE", "FOREGROUND_SERVICE_MEDIA_PLAYBACK", "WAKE_LOCK", "RECEIVE_BOOT_COMPLETED",
             "POST_NOTIFICATIONS", "ACCESS_NETWORK_STATE"):
    if f"android.permission.{nama}\"" not in teks:
        izin += f'    <uses-permission android:name="android.permission.{nama}" />\n'
if izin:
    teks = re.sub(r'(<manifest[^>]*>)', lambda m: m.group(1) + "\n" + izin, teks, count=1)
if "AdzanReceiver" not in teks:
    blok = '''        <receiver android:name=".AdzanReceiver" android:exported="false">
            <intent-filter>
                <action android:name="android.intent.action.BOOT_COMPLETED" />
                <action android:name="android.intent.action.MY_PACKAGE_REPLACED" />
                <action android:name="android.intent.action.TIME_SET" />
                <action android:name="android.intent.action.TIMEZONE_CHANGED" />
                <action android:name="android.intent.action.QUICKBOOT_POWERON" />
            </intent-filter>
        </receiver>
        <service android:name=".AdzanService" android:exported="false"
            android:foregroundServiceType="mediaPlayback" />
'''
    teks = teks.replace("</application>", blok + "    </application>", 1)
# Android 11+: mesin suara (TTS) hanya terlihat bila dideklarasikan di <queries>.
if "android.intent.action.TTS_SERVICE" not in teks:
    q = """    <queries>
        <intent>
            <action android:name="android.intent.action.TTS_SERVICE" />
        </intent>
    </queries>
"""
    teks = teks.replace("</manifest>", q + "</manifest>", 1)
p.write_text(teks)
print("Pemutar adzan native (AdzanReceiver/AdzanService) ditambahkan.")
