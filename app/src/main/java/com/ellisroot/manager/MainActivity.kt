package com.ellisroot.manager

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.compose.setContent
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Modifier
import androidx.compose.ui.unit.dp
import androidx.documentfile.provider.DocumentFile
import java.security.MessageDigest

class MainActivity : ComponentActivity() {
 private val picker = registerForActivityResult(ActivityResultContracts.OpenDocument()) { uri -> uri?.let { inspectFirmware(it) } }
 private var firmwareResult by mutableStateOf("No firmware file selected.")
 private var savedRecord by mutableStateOf("")
 private fun inspectFirmware(uri: Uri) {
  try { contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION) } catch (_: Exception) {}
  try {
   val digest = MessageDigest.getInstance("SHA-256")
   contentResolver.openInputStream(uri)?.use { input ->
    val buffer = ByteArray(8192)
    while (true) { val n = input.read(buffer); if (n < 0) break; digest.update(buffer, 0, n) }
   } ?: error("Could not open selected file")
   val hash = digest.digest().joinToString("") { "%02x".format(it) }
   val name = DocumentFile.fromSingleUri(this, uri)?.name ?: "selected file"
   val allowed = name.endsWith(".img", true) || name.endsWith(".zip", true) || name.endsWith(".bin", true)
   firmwareResult = "$name\nSHA-256: $hash\n" + if (allowed) "Format extension recognized; compatibility is NOT established." else "Unsupported extension. No flashing performed."
   savedRecord = getPreferences(MODE_PRIVATE).getString("history", "").orEmpty()
   savedRecord = (listOf("$name | $hash") + savedRecord.lines().filter { it.isNotBlank() }).take(10).joinToString("\n")
   getPreferences(MODE_PRIVATE).edit().putString("history", savedRecord).apply()
  } catch (e: Exception) { firmwareResult = "File inspection failed: " + e.message }
 }
 override fun onCreate(savedInstanceState: Bundle?) {
  super.onCreate(savedInstanceState)
  savedRecord = getPreferences(MODE_PRIVATE).getString("history", "No saved inspections.").orEmpty()
  setContent { EllisApp(deviceInfo(), rootInfo(), firmwareResult, savedRecord, { picker.launch(arrayOf("*/*")) }, {
   savedRecord = "Device snapshot saved: " + Build.MODEL + ", Android " + Build.VERSION.RELEASE
   getPreferences(MODE_PRIVATE).edit().putString("snapshot", savedRecord).apply()
  }) }
 }
 private fun deviceInfo() = listOf(
  "Manufacturer" to Build.MANUFACTURER, "Model" to Build.MODEL, "Device / codename" to Build.DEVICE,
  "Product" to Build.PRODUCT, "Android" to (Build.VERSION.RELEASE + " (API " + Build.VERSION.SDK_INT + ")"),
  "Build fingerprint" to Build.FINGERPRINT, "Hardware" to Build.HARDWARE
 )
 private fun rootInfo(): List<Pair<String,String>> {
  val magisk = packageManager.getInstalledPackages(0).any { it.packageName in setOf("com.topjohnwu.magisk", "io.github.huskydg.magisk") }
  val suPath = listOf("/system/bin/su", "/system/xbin/su", "/sbin/su").firstOrNull { java.io.File(it).exists() }
  val command = try {
   val p = Runtime.getRuntime().exec(arrayOf("sh", "-c", "su -c id"))
   val out = p.inputStream.bufferedReader().readText()
   val err = p.errorStream.bufferedReader().readText()
   val code = p.waitFor()
   if (code == 0 && out.contains("uid=0")) "Confirmed: superuser command returned uid=0." else "Not confirmed: su command did not return uid=0. $err".trim()
  } catch (e: Exception) { "Not confirmed: " + e.javaClass.simpleName }
  return listOf("Magisk app detected" to if (magisk) "Yes (app presence only; not proof of root)" else "No", "su binary path" to (suPath ?: "Not found in common paths"), "Working superuser" to command)
 }
}

@Composable
private fun EllisApp(device: List<Pair<String,String>>, root: List<Pair<String,String>>, firmware: String, history: String, onPick: () -> Unit, onSave: () -> Unit) {
 MaterialTheme(colorScheme = darkColorScheme(primary = androidx.compose.ui.graphics.Color(0xFFFF9B42), background = androidx.compose.ui.graphics.Color(0xFF101114), surface = androidx.compose.ui.graphics.Color(0xFF1B1D22))) {
  Column(Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(18.dp), verticalArrangement = Arrangement.spacedBy(12.dp)) {
   Text("ELLIS ROOT", style = MaterialTheme.typography.headlineLarge, color = MaterialTheme.colorScheme.primary)
   Text("Moto G Pure • Device diagnostics & guided root preparation")
   Card { Column(Modifier.padding(14.dp)) { Text("DEVICE INFORMATION", style = MaterialTheme.typography.titleMedium); device.forEach { (k,v) -> Text("$k: $v", style = MaterialTheme.typography.bodySmall) }; Button(onClick = onSave) { Text("Save device snapshot") } } }
   Card { Column(Modifier.padding(14.dp)) { Text("ROOT STATUS", style = MaterialTheme.typography.titleMedium); root.forEach { (k,v) -> Text("$k: $v", style = MaterialTheme.typography.bodySmall) }; Text("Magisk app presence alone is not root. Root is confirmed only when su returns uid=0.") } }
   Card { Column(Modifier.padding(14.dp)) { Text("FIRMWARE INSPECTION", style = MaterialTheme.typography.titleMedium); Text("Select a local file to calculate SHA-256. This build does not flash, patch, or declare firmware compatible."); Button(onClick = onPick) { Text("Choose firmware file") }; Text(firmware, style = MaterialTheme.typography.bodySmall) } }
   Card { Column(Modifier.padding(14.dp)) { Text("ROOTING WORKFLOW", style = MaterialTheme.typography.titleMedium); Text("1. Confirm exact model, carrier/software channel and bootloader unlock eligibility.\n2. Back up personal data. Unlocking normally wipes user data.\n3. Obtain exact matching stock firmware.\n4. Follow official Magisk boot-image patching instructions.\n5. Use Windows companion only after verifying images and commands.\n6. Reboot and verify superuser access here."); Text("This app cannot bypass a locked bootloader, defeat Android security, or root the phone by itself.") } }
   Card { Column(Modifier.padding(14.dp)) { Text("LOCAL HISTORY", style = MaterialTheme.typography.titleMedium); Text(history, style = MaterialTheme.typography.bodySmall) } }
   Text("Carrier/software channel and bootloader unlock status are not reliably exposed through the public Android API; verify them in device settings and Motorola's eligibility process.")
  }
 }
}
