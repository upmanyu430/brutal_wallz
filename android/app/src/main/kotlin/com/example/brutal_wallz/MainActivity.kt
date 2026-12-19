package com.example.brutal_wallz

import android.app.WallpaperManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.DisplayMetrics
import android.util.Log
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import kotlin.concurrent.thread
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    private val CHANNEL = "async_wallpaper"
    private val UPDATER_CHANNEL = "app_updater"
    private val LIFECYCLE_CHANNEL = "app_lifecycle"
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun getCachedEngineId(): String = BrutalWallzApplication.CACHED_ENGINE_ID

    override fun shouldDestroyEngineWithHost(): Boolean = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "set_home_wallpaper_file" -> applyFromFile(call.argument<String>("url"), WallpaperManager.FLAG_SYSTEM, result)
                "set_lock_wallpaper_file" -> applyFromFile(call.argument<String>("url"), WallpaperManager.FLAG_LOCK, result)
                "set_both_wallpaper_file", "set_wallpaper_file" -> applyFromFile(
                    call.argument<String>("url"),
                    WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK,
                    result
                )
                "set_home_wallpaper" -> applyFromUrl(call.argument<String>("url"), WallpaperManager.FLAG_SYSTEM, result)
                "set_lock_wallpaper" -> applyFromUrl(call.argument<String>("url"), WallpaperManager.FLAG_LOCK, result)
                "set_both_wallpaper", "set_wallpaper" -> applyFromUrl(
                    call.argument<String>("url"),
                    WallpaperManager.FLAG_SYSTEM or WallpaperManager.FLAG_LOCK,
                    result
                )
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, UPDATER_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "getAppVersion" -> {
                    try {
                        val pkgInfo = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val versionCode = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                            pkgInfo.longVersionCode.toInt()
                        } else {
                            @Suppress("DEPRECATION")
                            pkgInfo.versionCode
                        }
                        result.success(
                            mapOf(
                                "versionName" to (pkgInfo.versionName ?: "1.0.0"),
                                "versionCode" to versionCode
                            )
                        )
                    } catch (e: Exception) {
                        Log.e("BrutalWallz", "Failed to read app version", e)
                        result.error("VERSION_ERROR", e.message, null)
                    }
                }
                "canInstallPackages" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        result.success(packageManager.canRequestPackageInstalls())
                    } else {
                        result.success(true)
                    }
                }
                "openInstallPermissionSettings" -> {
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        try {
                            val intent = Intent(
                                Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                Uri.parse("package:$packageName")
                            ).apply {
                                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            }
                            startActivity(intent)
                            result.success(true)
                        } catch (e: Exception) {
                            Log.e("BrutalWallz", "Failed to open unknown app sources settings", e)
                            result.success(false)
                        }
                    } else {
                        result.success(true)
                    }
                }
                "installApk" -> {
                    val filePath = call.argument<String>("path")
                    if (filePath.isNullOrEmpty()) {
                        result.error("INVALID_PATH", "APK path is empty", null)
                        return@setMethodCallHandler
                    }
                    try {
                        val file = File(filePath)
                        if (!file.exists()) {
                            result.error("FILE_NOT_FOUND", "APK file does not exist: $filePath", null)
                            return@setMethodCallHandler
                        }
                        val uri = FileProvider.getUriForFile(
                            this,
                            "${applicationContext.packageName}.fileprovider",
                            file
                        )
                        val intent = Intent(Intent.ACTION_VIEW).apply {
                            setDataAndType(uri, "application/vnd.android.package-archive")
                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (e: Exception) {
                        Log.e("BrutalWallz", "Failed to launch APK installer", e)
                        result.error("INSTALL_ERROR", e.message, null)
                    }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LIFECYCLE_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "moveToBackground" -> {
                    moveTaskToBack(true)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun applyFromFile(filePath: String?, flag: Int, result: MethodChannel.Result) {
        if (filePath.isNullOrEmpty()) {
            result.success(false)
            return
        }
        val appContext = applicationContext
        val screenDimensions = getScreenDimensions()
        thread {
            try {
                val cleanPath = if (filePath.startsWith("file://")) filePath.substring(7) else filePath
                val file = File(cleanPath)
                if (!file.exists()) {
                    mainHandler.post { result.success(false) }
                    return@thread
                }
                val bitmap = BitmapFactory.decodeFile(file.absolutePath)
                if (bitmap == null) {
                    mainHandler.post { result.success(false) }
                    return@thread
                }
                applyBitmap(appContext, bitmap, flag, screenDimensions, result)
            } catch (e: Exception) {
                Log.e("BrutalWallz", "Failed to apply wallpaper from file", e)
                mainHandler.post { result.success(false) }
            }
        }
    }

    private fun applyFromUrl(url: String?, flag: Int, result: MethodChannel.Result) {
        if (url.isNullOrEmpty()) {
            result.success(false)
            return
        }
        val appContext = applicationContext
        val screenDimensions = getScreenDimensions()
        thread {
            var connection: HttpURLConnection? = null
            try {
                connection = (URL(url).openConnection() as? HttpURLConnection)?.apply {
                    connectTimeout = 10000
                    readTimeout = 10000
                }
                if (connection == null) {
                    mainHandler.post { result.success(false) }
                    return@thread
                }
                val bitmap = connection.inputStream.use { BitmapFactory.decodeStream(it) }
                if (bitmap == null) {
                    mainHandler.post { result.success(false) }
                    return@thread
                }
                applyBitmap(appContext, bitmap, flag, screenDimensions, result)
            } catch (e: Exception) {
                Log.e("BrutalWallz", "Failed to apply wallpaper from URL", e)
                mainHandler.post { result.success(false) }
            } finally {
                connection?.disconnect()
            }
        }
    }

    private fun applyBitmap(
        appContext: Context,
        source: Bitmap,
        flag: Int,
        screenDimensions: Pair<Int, Int>,
        result: MethodChannel.Result
    ) {
        val (screenWidth, screenHeight) = screenDimensions
        val fittedBitmap = fitBitmapToScreen(source, screenWidth, screenHeight)
        val wm = WallpaperManager.getInstance(appContext)
        if (screenWidth > 0 && screenHeight > 0) {
            try {
                wm.suggestDesiredDimensions(screenWidth, screenHeight)
            } catch (e: SecurityException) {
                Log.w("BrutalWallz", "suggestDesiredDimensions denied", e)
            }
        }
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                wm.setBitmap(fittedBitmap, null, true, flag)
            } else {
                wm.setBitmap(fittedBitmap)
            }
            mainHandler.post { result.success(true) }
        } finally {
            if (!fittedBitmap.isRecycled) {
                fittedBitmap.recycle()
            }
        }
    }

    private fun getScreenDimensions(): Pair<Int, Int> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windowManager.currentWindowMetrics.bounds
            Pair(bounds.width(), bounds.height())
        } else {
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.getRealMetrics(metrics)
            Pair(metrics.widthPixels, metrics.heightPixels)
        }
    }

    private fun fitBitmapToScreen(source: Bitmap, screenWidth: Int, screenHeight: Int): Bitmap {
        if (screenWidth <= 0 || screenHeight <= 0) return source
        if (source.width == screenWidth && source.height == screenHeight) return source

        val scale = maxOf(
            screenWidth.toFloat() / source.width.toFloat(),
            screenHeight.toFloat() / source.height.toFloat()
        )
        val scaledWidth = (source.width * scale).roundToInt().coerceAtLeast(screenWidth)
        val scaledHeight = (source.height * scale).roundToInt().coerceAtLeast(screenHeight)

        val scaled = if (scaledWidth != source.width || scaledHeight != source.height) {
            Bitmap.createScaledBitmap(source, scaledWidth, scaledHeight, true)
        } else {
            source
        }

        val xOffset = ((scaled.width - screenWidth) / 2).coerceAtLeast(0)
        val yOffset = ((scaled.height - screenHeight) / 2).coerceAtLeast(0)
        val cropped = Bitmap.createBitmap(scaled, xOffset, yOffset, screenWidth, screenHeight)

        if (scaled !== source && scaled !== cropped) {
            scaled.recycle()
        }
        if (source !== cropped) {
            source.recycle()
        }
        return cropped
    }
}
