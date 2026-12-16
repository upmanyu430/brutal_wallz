package com.example.brutal_wallz

import io.flutter.app.FlutterApplication
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.FlutterEngineCache
import io.flutter.embedding.engine.dart.DartExecutor

class BrutalWallzApplication : FlutterApplication() {
    companion object {
        const val CACHED_ENGINE_ID = "brutal_wallz_engine"
    }

    override fun onCreate() {
        super.onCreate()
        val flutterEngine = FlutterEngine(this)
        flutterEngine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint.createDefault()
        )
        FlutterEngineCache.getInstance().put(CACHED_ENGINE_ID, flutterEngine)
    }
}
