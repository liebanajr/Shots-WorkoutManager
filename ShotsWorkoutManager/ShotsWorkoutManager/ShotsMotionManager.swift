//
//  WorkoutManager.swift
//  Archery Motion Study WatchKit Extension
//
//  Created by Juan I Rodriguez on 12/12/2019.
//  Copyright © 2019 liebanajr. All rights reserved.
//

import WatchKit
import CoreMotion
import simd

struct MotionDataPoint {
    
    var accX : Double
    var accY : Double
    var accZ : Double
    var gyrX : Double
    var gyrY : Double
    var gyrZ : Double
    var gravX : Double
    var gravY : Double
    var gravZ : Double
    var transformedAccX : Double
    var transformedAccY : Double
    var transformedAccZ : Double
    var transformedGyrX : Double
    var transformedGyrY : Double
    var transformedGyrZ : Double
    var timeStamp : Double
    var universalTimeStamp : UInt64
    
    init(){
        
        accX = 0.0
        accY = 0.0
        accZ = 0.0
        gyrX = 0.0
        gyrY = 0.0
        gyrZ = 0.0
        gravX = 0.0
        gravY = 0.0
        gravZ = 0.0
        transformedAccX = 0.0
        transformedAccY = 0.0
        transformedAccZ = 0.0
        transformedGyrX = 0.0
        transformedGyrY = 0.0
        transformedGyrZ = 0.0
        timeStamp = 0.0
        universalTimeStamp = 0
        
    }
    
}

protocol ShotsMotionManagerDelegate {
    func motionManager(didAppend dataPoint: MotionDataPoint)
}

public class ShotsMotionManager: NSObject {
    
    var motionDataPoints : Array<MotionDataPoint>
    var motion : CMMotionManager?
    var timeStamp : Double
    
    var delegate : ShotsMotionManagerDelegate?
        
    public var isCrownInverted = false
    public var isWatchHandInverted = false
    /// Signs that express a sample as a left wrist with the crown towards the hand would have
    /// recorded it. Turning the watch round on the same wrist is half a turn about z, so x and y
    /// change sign on everything. The other wrist is a mirror image, which is not a rotation:
    /// acceleration and gravity change sign on one axis, rotation rate on the other two.
    /// (Until December 2026 both cases were treated as a half turn, which left right-wrist data
    /// mirrored. See shots-ml/docs/coordinate-frames.md.)
    private var vectorSigns = simd_double3(1, 1, 1)
    private var rotationSigns = simd_double3(1, 1, 1)
    /// `CMDeviceMotion.timestamp` of the first sample since the buffer was last emptied.
    private var firstSensorTimestamp: TimeInterval?
    
    var sampleInterval = 1.0/30.0
    
    init(sampleFrequency f : Double) {
        motionDataPoints = []
        timeStamp = 0.0
        sampleInterval = 1.0 / f
        
        super.init()
    }
    
//    MARK: Managing data
    
    public func emptyMotionDataPoints() {
        Log.info("Removing all motion data and resetting timeStamp")
        timeStamp = 0.0
        firstSensorTimestamp = nil
        motionDataPoints.removeAll(keepingCapacity: false)
    }
    
    public func toCSVString() -> String{
        
        var resultString = K.csvTextHeader
        
        for dataPoint in motionDataPoints {
            
            resultString.append(String(format: K.timeStampPrecision, dataPoint.timeStamp) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.accX * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.accY * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.accZ * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.gyrX * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.gyrY * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.gyrZ * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.transformedAccX * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.transformedAccY * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.transformedAccZ * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.transformedGyrX * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.transformedGyrY * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.transformedGyrZ * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.gravX * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.gravY * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append(String(format: K.sensorPrecision, dataPoint.gravZ * K.sensorScaleFactor) + K.csvSeparator)
            resultString.append("\(dataPoint.universalTimeStamp)\n")
            
        }
        
        return resultString
        
    }
        
    private func storeDeviceMotion(_ deviceMotion: CMDeviceMotion, _ timeStamp: Double) -> MotionDataPoint{
        
        var motionDataPoint = MotionDataPoint()
        motionDataPoint.accX = deviceMotion.userAcceleration.x * vectorSigns.x
        motionDataPoint.accY = deviceMotion.userAcceleration.y * vectorSigns.y
        motionDataPoint.accZ = deviceMotion.userAcceleration.z * vectorSigns.z
        motionDataPoint.gyrX = deviceMotion.rotationRate.x * rotationSigns.x
        motionDataPoint.gyrY = deviceMotion.rotationRate.y * rotationSigns.y
        motionDataPoint.gyrZ = deviceMotion.rotationRate.z * rotationSigns.z
        motionDataPoint.gravX = deviceMotion.gravity.x * vectorSigns.x
        motionDataPoint.gravY = deviceMotion.gravity.y * vectorSigns.y
        motionDataPoint.gravZ = deviceMotion.gravity.z * vectorSigns.z
        
        
        let accVector = [motionDataPoint.accX,motionDataPoint.accY,motionDataPoint.accZ]
        let gyrVector = [motionDataPoint.gyrX,motionDataPoint.gyrY,motionDataPoint.gyrZ]
        let gravityVector = [motionDataPoint.gravX,motionDataPoint.gravY,motionDataPoint.gravZ]
        let transformedAccVector = ShotsMotionManager.transformVectorReferenceFrameWithGravity(vector: accVector, gravity: gravityVector)
        let transformedGyrVector = ShotsMotionManager.transformVectorReferenceFrameWithGravity(vector: gyrVector, gravity: gravityVector)
        
        motionDataPoint.transformedAccX = transformedAccVector[0]
        motionDataPoint.transformedAccY = transformedAccVector[1]
        motionDataPoint.transformedAccZ = transformedAccVector[2]
        motionDataPoint.transformedGyrX = transformedGyrVector[0]
        motionDataPoint.transformedGyrY = transformedGyrVector[1]
        motionDataPoint.transformedGyrZ = transformedGyrVector[2]
        
        motionDataPoint.timeStamp = timeStamp
        let universalTimeStamp = UInt64(Date().timeIntervalSince1970 * 1000)
        motionDataPoint.universalTimeStamp = universalTimeStamp
        
        motionDataPoints.append(motionDataPoint)
        return motionDataPoint
        
    }
    
    private func performDatapointActions(_ dataPoint : CMDeviceMotion?, _ error: Error?){
        if error != nil {
            Log.error("Encountered error while starting device motion updates: \(error!)")
        }
        if let deviceMotion = dataPoint {
            // The sensor's own clock. Counting samples times the interval was wrong by about 10%:
            // asked for 1/30 s, the watch delivers a sample every ~30.2 ms.
            if firstSensorTimestamp == nil { firstSensorTimestamp = deviceMotion.timestamp }
            timeStamp = deviceMotion.timestamp - (firstSensorTimestamp ?? deviceMotion.timestamp)
            let dataPoint = self.storeDeviceMotion(deviceMotion, timeStamp)
//            Add sample and perform activity prediction
            delegate?.motionManager(didAppend: dataPoint)
        }
    }
    
//    MARK: Managing device motion

    
    func startMotionUpdates(){
        
        motion = CMMotionManager()
        motion!.deviceMotionUpdateInterval = sampleInterval
        
        isCrownInverted = WKInterfaceDevice.current().crownOrientation == .left
        isWatchHandInverted = WKInterfaceDevice.current().wristLocation == .right
        switch (isWatchHandInverted, isCrownInverted) {
        case (false, false):    // left wrist, crown towards the hand: the reference
            vectorSigns = simd_double3(1, 1, 1)
            rotationSigns = simd_double3(1, 1, 1)
        case (false, true):     // left wrist, crown towards the elbow: half a turn about z
            vectorSigns = simd_double3(-1, -1, 1)
            rotationSigns = simd_double3(-1, -1, 1)
        case (true, true):      // right wrist, crown towards the hand: mirror of y
            vectorSigns = simd_double3(1, -1, 1)
            rotationSigns = simd_double3(-1, 1, -1)
        case (true, false):     // right wrist, crown towards the elbow: mirror of x
            vectorSigns = simd_double3(-1, 1, 1)
            rotationSigns = simd_double3(1, -1, -1)
        }
        Log.info("Wrist right: \(isWatchHandInverted), crown left: \(isCrownInverted)")
        
        if motion!.isDeviceMotionAvailable {
            
            Log.trace("Starting motion updates...")
            timeStamp = 0.0
            firstSensorTimestamp = nil
            motion!.startDeviceMotionUpdates(to: .main) { (deviceMotion, error) in
                self.performDatapointActions(deviceMotion, error)
            }
            
        } else {
            Log.warning("Device motion not available")
        }
        
    }
    
    func pauseMotionUpdates(){
        Log.trace("Pausing motion updates")
        motion?.stopDeviceMotionUpdates()
    }
    
    func resumeMotionUpdates(){
        Log.trace("Resuming motion updates")
        motion?.startDeviceMotionUpdates(to: .main) { (deviceMotion, error) in
            self.performDatapointActions(deviceMotion, error)
        }
    }
    
    func stopMotionUpdates() {
        
        Log.trace("Stopping motion updates...")
        motion?.stopDeviceMotionUpdates()
        motion = nil
        
    }
    
//    MARK: Utility geometric functions
    private static func calculateAngle(vectorA a: simd_double3, vectorB b: simd_double3) -> Double{
        let norm_a = simd_normalize(a)
        let norm_b = simd_normalize(b)
        let dotProduct = simd_dot(norm_a, norm_b)
        let angle = acos(dotProduct)

        return angle
    }

    static func transformVectorReferenceFrameWithGravity(vector: [Double], gravity g: [Double]) -> [Double]{
        guard vector.count == 3 && g.count == 3 else {Log.error("Vectors are not 3D");return vector}
        let v = simd_double3(vector[0], vector[1], vector[2])
        let used_g = -simd_normalize(simd_double3(g[0], g[1], g[2]))
        let z_axis = simd_double3(0.0,0.0,1.0)
        let rotation_angle = calculateAngle(vectorA: used_g, vectorB: z_axis)
        let rotation_axis = simd_normalize(simd_cross(used_g,z_axis))
        let quaternion = simd_quatd(angle: rotation_angle, axis: rotation_axis)
        let resultVector = quaternion.act(v)

        return [resultVector.x,resultVector.y,resultVector.z]
    }

}
