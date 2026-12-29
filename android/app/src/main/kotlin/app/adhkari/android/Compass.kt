package app.adhkari.android

import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.hardware.display.DisplayManager
import android.view.Display
import android.view.Surface
import io.flutter.plugin.common.EventChannel

/**
 * The Android side of lib/core/compass.dart: the heading of the top of the
 * screen from true north. The sensors run only while Dart listens.
 */
class Compass(private val context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var events: EventChannel.EventSink? = null
    private var declination = 0f
    private var magnetometerAccuracy = SensorManager.SENSOR_STATUS_ACCURACY_HIGH

    private val matrix = FloatArray(9)
    private val turned = FloatArray(9)
    private val orientation = FloatArray(3)

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        stop()
        val rotation = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            ?: sensors.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        val place = arguments as? Map<*, *>
        val latitude = (place?.get("latitude") as? Number)?.toFloat()
        val longitude = (place?.get("longitude") as? Number)?.toFloat()
        if (rotation == null || latitude == null || longitude == null) {
            sink.error("no_sensor", null, null)
            return
        }
        // The angle between magnetic and true north at that place today.
        declination =
            GeomagneticField(latitude, longitude, 0f, System.currentTimeMillis()).declination
        events = sink
        sensors.registerListener(this, rotation, SensorManager.SENSOR_DELAY_UI)
        // Listened to only for its accuracy, which the rotation vector often
        // does not report.
        sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)?.let {
            sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_NORMAL)
        }
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sensors.unregisterListener(this)
        events = null
        magnetometerAccuracy = SensorManager.SENSOR_STATUS_ACCURACY_HIGH
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) magnetometerAccuracy = accuracy
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.sensor.type == Sensor.TYPE_MAGNETIC_FIELD) return
        // Some phones send more values than getRotationMatrixFromVector takes.
        val vector = if (event.values.size > 4) event.values.copyOf(4) else event.values
        SensorManager.getRotationMatrixFromVector(matrix, vector)
        // The axes of the sensor do not turn with the screen.
        val (x, y) = when (screenRotation()) {
            Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
            Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
            Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
            else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
        }
        SensorManager.remapCoordinateSystem(matrix, x, y, turned)
        SensorManager.getOrientation(turned, orientation)
        val magnetic = Math.toDegrees(orientation[0].toDouble())
        // The fifth value is the estimated error of the heading in radians, or -1.
        val error = if (event.values.size > 4) event.values[4] else -1f
        events?.success(
            mapOf(
                "heading" to (magnetic + declination + 360) % 360,
                "low" to (
                    magnetometerAccuracy <= SensorManager.SENSOR_STATUS_ACCURACY_LOW ||
                        error > MAX_ERROR_RADIANS
                    ),
            ),
        )
    }

    private fun screenRotation(): Int {
        val displays = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        return displays.getDisplay(Display.DEFAULT_DISPLAY)?.rotation ?: Surface.ROTATION_0
    }

    private companion object {
        // About 30 degrees.
        const val MAX_ERROR_RADIANS = 0.52f
    }
}
