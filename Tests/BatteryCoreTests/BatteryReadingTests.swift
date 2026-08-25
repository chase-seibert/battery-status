import XCTest

@testable import BatteryCore

final class BatteryReadingTests: XCTestCase {
  func testLevelIsClampedAndRounded() {
    let reading = makeReading(level: 1.4)
    XCTAssertEqual(reading.level, 1)
    XCTAssertEqual(reading.percentage, 100)
  }

  func testFreshnessBoundaries() {
    let now = Date(timeIntervalSince1970: 100_000)
    XCTAssertEqual(makeReading(timestamp: now.addingTimeInterval(-30)).freshness(now: now), .now)
    XCTAssertEqual(
      makeReading(timestamp: now.addingTimeInterval(-12 * 60)).freshness(now: now), .minutes(12))
    XCTAssertEqual(
      makeReading(timestamp: now.addingTimeInterval(-3 * 3_600)).freshness(now: now), .hours(3))
    XCTAssertEqual(
      makeReading(timestamp: now.addingTimeInterval(-30 * 3_600)).freshness(now: now), .yesterday)
    XCTAssertEqual(
      makeReading(timestamp: now.addingTimeInterval(-49 * 3_600)).freshness(now: now), .stale)
  }

  func testUnavailableLevelWinsOverTimestamp() {
    XCTAssertEqual(makeReading(level: nil).freshness(), .unavailable)
    XCTAssertEqual(makeReading(level: nil).urgency(), .unavailable)
  }

  func testUrgencyUsesThresholdAndChargingState() {
    XCTAssertEqual(makeReading(level: 0.08).urgency(), .critical)
    XCTAssertEqual(makeReading(level: 0.16).urgency(), .low)
    XCTAssertEqual(makeReading(level: 0.16, chargingState: .charging).urgency(), .normal)
    XCTAssertEqual(makeReading(level: 0.8).urgency(), .normal)
  }

  func testHardwareNamesAreMadeHumanReadable() {
    XCTAssertEqual(DeviceClassification.displayName(for: "InternalBattery-0"), "This Mac")
    XCTAssertEqual(DeviceClassification.displayName(for: "AirPods Charging Case"), "AirPods Case")
    XCTAssertEqual(DeviceClassification.displayName(for: "Magic Mouse"), "Magic Mouse")
  }

  func testAirPodsCaseIsIncludedWithoutAnAutomaticLevel() {
    XCTAssertTrue(
      DeviceClassification.isRecognizedBatteryDevice(
        name: "AirPods Charging Case",
        hasBattery: false
      )
    )
    XCTAssertFalse(
      DeviceClassification.isRecognizedBatteryDevice(
        name: "USB Audio Device",
        hasBattery: false
      )
    )
  }

  func testCompanionPacketCreatesNearbyPhoneReading() throws {
    let timestamp = Date(timeIntervalSince1970: 1_700_000_000)
    let packet = CompanionBatteryPacket(
      deviceID: "phone-id",
      name: "This iPhone",
      level: 0.85,
      chargingState: "charging",
      timestamp: timestamp
    )
    let decoded = try JSONDecoder().decode(
      CompanionBatteryPacket.self,
      from: JSONEncoder().encode(packet)
    )
    let reading = try XCTUnwrap(decoded.batteryReading())

    XCTAssertEqual(reading.deviceID, "companion-phone-id")
    XCTAssertEqual(reading.name, "This iPhone")
    XCTAssertEqual(reading.percentage, 85)
    XCTAssertEqual(reading.chargingState, .charging)
    XCTAssertEqual(reading.timestamp, timestamp)
    XCTAssertEqual(reading.source, .companion)
  }

  func testCompanionPacketRejectsInvalidVersionAndLevel() {
    XCTAssertNil(
      CompanionBatteryPacket(
        version: 2,
        deviceID: "phone-id",
        name: "This iPhone",
        level: 0.5,
        chargingState: "charging",
        timestamp: .now
      ).batteryReading()
    )
    XCTAssertNil(
      CompanionBatteryPacket(
        deviceID: "phone-id",
        name: "This iPhone",
        level: 1.5,
        chargingState: "charging",
        timestamp: .now
      ).batteryReading()
    )
  }

  func testManualDeviceDueDateAndReading() {
    let checkedAt = Date(timeIntervalSince1970: 1_700_000_000)
    let device = ManualBatteryDevice(
      id: "remote",
      name: "TV Remote",
      deviceType: .remote,
      level: 0.42,
      checkIntervalDays: 30,
      lastCheckedAt: checkedAt,
      modifiedAt: checkedAt
    )

    XCTAssertEqual(device.dueAt, checkedAt.addingTimeInterval(30 * 86_400))
    XCTAssertFalse(device.isOverdue(now: device.dueAt.addingTimeInterval(-1)))
    XCTAssertTrue(device.isOverdue(now: device.dueAt))
    XCTAssertEqual(device.batteryReading.deviceID, "manual-remote")
    XCTAssertEqual(device.batteryReading.percentage, 42)
    XCTAssertEqual(device.batteryReading.source, .manual)
  }

  func testManualDeviceMergeUsesLatestModificationAndPreservesDeletion() {
    let older = Date(timeIntervalSince1970: 100)
    let newer = Date(timeIntervalSince1970: 200)
    let device = ManualBatteryDevice(
      id: "remote",
      name: "TV Remote",
      level: 0.8,
      checkIntervalDays: 30,
      modifiedAt: older
    )
    let deletion = ManualBatteryDevice(
      id: "remote",
      name: "TV Remote",
      level: 0.8,
      checkIntervalDays: 30,
      modifiedAt: newer,
      isDeleted: true
    )

    XCTAssertEqual(ManualDeviceMerger.merge([[deletion], [device]]), [deletion])
  }

  func testChunkedSyncRoundTripsLargeCatalogOutOfOrder() throws {
    let payload = Data((0..<4_096).map { UInt8($0 % 251) })
    let packets = try SyncChunkCodec.makeChunks(
      payload: payload,
      maximumPacketSize: 53,
      messageID: UInt32.max
    )
    XCTAssertGreaterThan(packets.count, 1)

    var assembler = SyncChunkAssembler()
    var result: Data?
    for packet in packets.reversed() {
      if let completed = try assembler.append(packet) { result = completed }
    }
    XCTAssertEqual(result, payload)
  }

  private func makeReading(
    level: Double? = 0.5,
    chargingState: ChargingState = .discharging,
    timestamp: Date = .now
  ) -> BatteryReading {
    BatteryReading(
      deviceID: "test-device",
      name: "Test Battery",
      deviceType: .accessory,
      level: level,
      chargingState: chargingState,
      timestamp: timestamp,
      source: .manual
    )
  }
}
