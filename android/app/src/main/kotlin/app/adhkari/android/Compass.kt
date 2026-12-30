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
import kotlin.math.sqrt

/**
 * The Android side of lib/core/compass.dart. It only reads the sensors: the
 * arithmetic of the heading is in Dart, where it is tested. The sensors run
 * only while Dart listens.
 */
class Compass(private val context: Context) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var events: EventChannel.EventSink? = null
    private var declination = 0f
    private var expectedField = 0f
    private var field = 0f
    private var accuracy = SensorManager.SENSOR_STATUS_ACCURACY_HIGH
    private var gyroscope = false

    private val matrix = FloatArray(9)
    private var gravity: FloatArray? = null
    private var magnetic: FloatArray? = null

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink) {
        stop()
        val place = arguments as? Map<*, *>
        val latitude = (place?.get("latitude") as? Number)?.toFloat()
        val longitude = (place?.get("longitude") as? Number)?.toFloat()
        val altitude = (place?.get("altitude") as? Number)?.toFloat() ?: 0f
        val magnetometer = sensors.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
        gyroscope = sensors.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null
        val fused = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        val geomagnetic = sensors.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        val accelerometer = sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
        // The fused vector is the steadiest, but only as good as its gyroscope.
        val rotation = if (gyroscope) fused ?: geomagnetic else geomagnetic
        val gravitySensor = if (rotation == null) accelerometer else null
        val usable = rotation != null || (gravitySensor != null && magnetometer != null) || fused != null
        if (!usable || latitude == null || longitude == null) {
            sink.error("no_sensor", null, null)
            return
        }
        // The angle between magnetic and true north, and the strength of the
        // field of the Earth, at that place today.
        val earth = GeomagneticField(latitude, longitude, altitude, System.currentTimeMillis())
        declination = earth.declination
        // Nanotesla to the microtesla of the sensor.
        expectedField = earth.fieldStrength / 1000f
        events = sink
        val vector = rotation ?: if (gravitySensor == null || magnetometer == null) fused else null
        if (vector != null) {
            sensors.registerListener(this, vector, SensorManager.SENSOR_DELAY_UI)
        } else {
            gravitySensor?.let { sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
        }
        // For its strength and its accuracy, which a rotation vector often
        // does not report.
        magnetometer?.let { sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_UI) }
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sensors.unregisterListener(this)
        events = null
        gravity = null
        magnetic = null
        field = 0f
        accuracy = SensorManager.SENSOR_STATUS_ACCURACY_HIGH
    }

    override fun onAccuracyChanged(sensor: Sensor, accuracy: Int) {
        if (sensor.type == Sensor.TYPE_MAGNETIC_FIELD) this.accuracy = accuracy
    }

    override fun onSensorChanged(event: SensorEvent) {
        when (event.sensor.type) {
            Sensor.TYPE_MAGNETIC_FIELD -> {
                val v = event.values
                field = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
                accuracy = event.accuracy
                magnetic = v.copyOf(3)
            }
            Sensor.TYPE_ACCELEROMETER -> {
                gravity = event.values.copyOf(3)
                val g = gravity ?: return
                val m = magnetic ?: return
                if (SensorManager.getRotationMatrix(matrix, null, g, m)) send(event.timestamp, -1f)
            }
            else -> {
                // Some phones send more values than getRotationMatrixFromVector takes.
                val vector = if (event.values.size > 4) event.values.copyOf(4) else event.values
                SensorManager.getRotationMatrixFromVector(matrix, vector)
                // The fifth value is the estimated error in radians, or -1.
                send(event.timestamp, if (event.values.size > 4) event.values[4] else -1f)
            }
        }
    }

    private fun send(time: Long, error: Float) {
        events?.success(
            mapOf(
                "matrix" to DoubleArray(9) { matrix[it].toDouble() },
                "screen" to screenRotation(),
                "time" to time,
                "declination" to declination.toDouble(),
                "accuracy" to accuracy,
                "error" to error.toDouble(),
                "field" to field.toDouble(),
                "expected" to expectedField.toDouble(),
                "gyro" to gyroscope,
            ),
        )
    }

    /** How the screen is turned, in quarters. */
    private fun screenRotation(): Int {
        val displays = context.getSystemService(Context.DISPLAY_SERVICE) as DisplayManager
        return when (displays.getDisplay(Display.DEFAULT_DISPLAY)?.rotation) {
            Surface.ROTATION_90 -> 1
            Surface.ROTATION_180 -> 2
            Surface.ROTATION_270 -> 3
            else -> 0
        }
    }
}
