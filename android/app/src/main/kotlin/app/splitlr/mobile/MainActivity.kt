package app.splitlr.mobile

import android.Manifest
import android.content.ActivityNotFoundException
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Drawable
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Environment
import android.provider.ContactsContract.CommonDataKinds.Phone
import android.provider.ContactsPickerSessionContract
import android.provider.MediaStore
import android.widget.Toast
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import kotlin.concurrent.thread

// A FragmentActivity because the fingerprint prompt needs one.
class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        // Newer phones fade their start screen out. The app goes on from the same picture,
        // so it can just be gone.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            splashScreen.setOnExitAnimationListener { it.remove() }
        }
        super.onCreate(savedInstanceState)
    }

    private var toSave: Pair<ByteArray, MethodChannel.Result>? = null

    /** Android's own "Save as" screen, which can save to the phone or to Drive. */
    private val saveAs =
        registerForActivityResult(ActivityResultContracts.CreateDocument("application/json")) { place ->
            val (bytes, result) = toSave ?: return@registerForActivityResult
            toSave = null
            if (place == null) {
                result.success("cancelled")
                return@registerForActivityResult
            }
            thread {
                val done = try {
                    contentResolver.openOutputStream(place, "wt")!!.use { it.write(bytes) }
                    "saved"
                } catch (_: Exception) {
                    "failed"
                }
                runOnUiThread { result.success(done) }
            }
        }

    private var picking: MethodChannel.Result? = null

    /** The phone's own contact list. It lets the app read whoever was tapped, and nobody else. */
    private val contactList =
        registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { answer ->
            // Nobody waits for the answer if Android restarted the app in the meantime.
            val result = picking ?: return@registerForActivityResult
            picking = null
            val tapped = if (answer.resultCode == RESULT_OK) answer.data?.data else null
            if (tapped == null) {
                result.success(emptyList<Any>())
                return@registerForActivityResult
            }
            thread {
                val people = try {
                    numbersOf(tapped)
                } catch (_: Exception) {
                    emptyList()
                }
                runOnUiThread { result.success(people) }
            }
        }

    private var asking: MethodChannel.Result? = null

    private val contactsPermission =
        registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
            notes.edit().putBoolean(ASKED, true).apply()
            asking?.success(granted)
            asking = null
        }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitlr/window")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hideFromRecents" -> {
                        hideFromRecents(call.arguments as Boolean)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitlr/files")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "saveAs" -> save(call.argument<String>("name")!!, call.argument<ByteArray>("bytes")!!, result)
                    "savePicture" ->
                        reply(result) { savePicture(call.argument<String>("name")!!, call.argument<ByteArray>("bytes")!!) }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitlr/contacts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pick" -> pickContacts(call.arguments as Boolean, result)
                    "access" -> result.success(contactsAccess())
                    "ask" -> askForContacts(result)
                    "all" -> reply(result) { numbersOf(Phone.CONTENT_URI, "${Phone.SORT_KEY_PRIMARY} ASC") }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "splitlr/pay")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "apps" -> reply(result) { paymentApps() }
                    "open" -> result.success(open(call.argument<String>("app")!!, call.argument<String>("words")!!))
                    else -> result.notImplemented()
                }
            }
    }

    /** Works out an answer without holding up the page. */
    private fun reply(result: MethodChannel.Result, work: () -> Any?) {
        thread {
            try {
                val answer = work()
                runOnUiThread { result.success(answer) }
            } catch (e: Exception) {
                runOnUiThread { result.error("failed", e.message, null) }
            }
        }
    }

    /** Every app that can pay by UPI, with its name and picture. */
    private fun paymentApps(): List<Map<String, Any?>> =
        packageManager.queryIntentActivities(Intent(Intent.ACTION_VIEW, Uri.parse("upi://pay")), 0)
            .map { it.activityInfo.applicationInfo }
            .distinctBy { it.packageName }
            .filter { packageManager.getLaunchIntentForPackage(it.packageName) != null }
            .map {
                mapOf(
                    "id" to it.packageName,
                    "name" to packageManager.getApplicationLabel(it).toString(),
                    "icon" to picture(packageManager.getApplicationIcon(it)),
                )
            }

    private fun picture(icon: Drawable): ByteArray {
        val side = 168
        val bitmap = Bitmap.createBitmap(side, side, Bitmap.Config.ARGB_8888)
        icon.setBounds(0, 0, side, side)
        icon.draw(Canvas(bitmap))
        return ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    }

    /**
     * Opens a payment app at its start. Paying a person through a link that is filled in already
     * is something these apps have to refuse (NPCI/UPI/CC/01, 7.9), so what they need is on the
     * clipboard by now. [words] stay on the screen for a moment after the app has opened.
     */
    private fun open(app: String, words: String): Boolean {
        val start = packageManager.getLaunchIntentForPackage(app) ?: return false
        Toast.makeText(applicationContext, words, Toast.LENGTH_LONG).show()
        return try {
            startActivity(start)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    /** Puts a picture where payment apps look for a code to scan. Before Android 10 that needs a permission. */
    private fun savePicture(name: String, bytes: ByteArray): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return false
        val about = ContentValues().apply {
            put(MediaStore.Images.Media.DISPLAY_NAME, name)
            put(MediaStore.Images.Media.MIME_TYPE, "image/png")
            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/Splitlr")
        }
        val place = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, about) ?: return false
        contentResolver.openOutputStream(place)!!.use { it.write(bytes) }
        return true
    }

    private val notes get() = getSharedPreferences("splitlr", MODE_PRIVATE)

    /** "granted", "ask" while nobody was asked yet, or "none" for good. Nobody is asked twice. */
    private fun contactsAccess(): String {
        val wanted = packageManager.getPackageInfo(packageName, PackageManager.GET_PERMISSIONS).requestedPermissions
        return when {
            wanted?.contains(Manifest.permission.READ_CONTACTS) != true -> "none"
            checkSelfPermission(Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED -> "granted"
            notes.getBoolean(ASKED, false) -> "none"
            else -> "ask"
        }
    }

    private fun askForContacts(result: MethodChannel.Result) {
        if (asking != null) return result.success(false)
        asking = result
        contactsPermission.launch(Manifest.permission.READ_CONTACTS)
    }

    private fun save(name: String, bytes: ByteArray, result: MethodChannel.Result) {
        if (toSave != null) return result.success("cancelled")
        toSave = Pair(bytes, result)
        try {
            saveAs.launch(name)
        } catch (_: ActivityNotFoundException) {
            toSave = null
            result.success("unavailable")
        }
    }

    /** Before Android 17 it's one person at a time. */
    private fun pickContacts(several: Boolean, result: MethodChannel.Result) {
        if (picking != null) return result.success(emptyList<Any>())
        val list = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.CINNAMON_BUN) {
            Intent(ContactsPickerSessionContract.ACTION_PICK_CONTACTS)
                // As long as the app targets an older Android it only gets an empty page without
                // this, though the documentation doesn't say so.
                .putExtra(Intent.EXTRA_USE_SYSTEM_CONTACTS_PICKER, true)
                .putExtra(Intent.EXTRA_ALLOW_MULTIPLE, several)
                .putStringArrayListExtra(
                    ContactsPickerSessionContract.EXTRA_PICK_CONTACTS_REQUESTED_DATA_FIELDS,
                    arrayListOf(Phone.CONTENT_ITEM_TYPE),
                )
        } else {
            Intent(Intent.ACTION_PICK, Phone.CONTENT_URI)
        }
        try {
            contactList.launch(list)
            picking = result
        } catch (_: ActivityNotFoundException) {
            result.error("unavailable", null, null)
        }
    }

    /** Someone with several numbers has a row for each. */
    private fun numbersOf(from: Uri, order: String? = null): List<Map<String, Any?>> {
        val columns = arrayOf(Phone.LOOKUP_KEY, Phone.DISPLAY_NAME, Phone.NUMBER, Phone.TYPE)
        val people = mutableListOf<Map<String, Any?>>()
        contentResolver.query(from, columns, null, null, order)?.use {
            while (it.moveToNext()) {
                people += mapOf(
                    "key" to it.getString(0),
                    "name" to it.getString(1),
                    "phone" to it.getString(2),
                    "mobile" to (it.getInt(3) == Phone.TYPE_MOBILE),
                )
            }
        }
        return people
    }

    /** With a PIN set, keeps amounts out of the app switcher's preview. */
    private fun hideFromRecents(hide: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hide)
        }
    }

    private companion object {
        const val ASKED = "askedForContacts"
    }
}
