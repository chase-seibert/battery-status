import Foundation

public struct ManualBatteryDevice: Codable, Hashable, Identifiable, Sendable {
  public let id: String
  public var name: String
  public var deviceType: DeviceType
  public var level: Double
  public var checkIntervalDays: Int
  public var lastCheckedAt: Date
  public var modifiedAt: Date
  public var isDeleted: Bool

  public init(
    id: String = UUID().uuidString,
    name: String,
    deviceType: DeviceType = .accessory,
    level: Double,
    checkIntervalDays: Int,
    lastCheckedAt: Date = .now,
    modifiedAt: Date = .now,
    isDeleted: Bool = false
  ) {
    self.id = id
    self.name = name
    self.deviceType = deviceType
    self.level = min(max(level, 0), 1)
    self.checkIntervalDays = min(max(checkIntervalDays, 1), 365)
    self.lastCheckedAt = lastCheckedAt
    self.modifiedAt = modifiedAt
    self.isDeleted = isDeleted
  }

  public var dueAt: Date {
    lastCheckedAt.addingTimeInterval(Double(checkIntervalDays) * 86_400)
  }

  public func isOverdue(now: Date = .now) -> Bool {
    !isDeleted && dueAt <= now
  }

  public var batteryReading: BatteryReading {
    BatteryReading(
      deviceID: "manual-\(id)",
      name: name,
      deviceType: deviceType,
      level: level,
      chargingState: .unknown,
      timestamp: lastCheckedAt,
      source: .manual
    )
  }
}

public enum ManualDeviceMerger {
  public static func merge(_ collections: [[ManualBatteryDevice]]) -> [ManualBatteryDevice] {
    Dictionary(grouping: collections.flatMap { $0 }, by: \.id)
      .compactMap { _, candidates in
        candidates.max {
          if $0.modifiedAt != $1.modifiedAt { return $0.modifiedAt < $1.modifiedAt }
          return !$0.isDeleted && $1.isDeleted
        }
      }
      .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
  }
}

public struct SyncedBatteryDevice: Codable, Hashable, Identifiable, Sendable {
  public let deviceID: String
  public let name: String
  public let deviceType: DeviceType
  public let level: Double?
  public let chargingState: ChargingState
  public let timestamp: Date
  public let source: BatterySource

  public var id: String { deviceID }

  public init(reading: BatteryReading) {
    deviceID = reading.deviceID
    name = reading.name
    deviceType = reading.deviceType
    level = reading.level
    chargingState = reading.chargingState
    timestamp = reading.timestamp
    source = reading.source
  }

  public var batteryReading: BatteryReading {
    BatteryReading(
      deviceID: deviceID,
      name: name,
      deviceType: deviceType,
      level: level,
      chargingState: chargingState,
      timestamp: timestamp,
      source: source
    )
  }
}

public struct CompanionSyncEnvelope: Codable, Equatable, Sendable {
  public let version: Int
  public let sentAt: Date
  public let phoneBattery: CompanionBatteryPacket?
  public let manualDevices: [ManualBatteryDevice]
  public let macDevices: [SyncedBatteryDevice]

  public init(
    version: Int = 2,
    sentAt: Date = .now,
    phoneBattery: CompanionBatteryPacket? = nil,
    manualDevices: [ManualBatteryDevice],
    macDevices: [SyncedBatteryDevice] = []
  ) {
    self.version = version
    self.sentAt = sentAt
    self.phoneBattery = phoneBattery
    self.manualDevices = manualDevices
    self.macDevices = macDevices
  }

  public var isSupported: Bool { version == 2 }
}

public enum SyncChunkError: Error, Equatable {
  case packetTooSmall
  case invalidHeader
  case invalidChunk
  case payloadTooLarge
}

public struct SyncChunk: Equatable, Sendable {
  public let messageID: UInt32
  public let index: Int
  public let count: Int
  public let payload: Data
}

public enum SyncChunkCodec {
  private static let magic: UInt8 = 0xBB
  private static let version: UInt8 = 1
  private static let headerSize = 10

  public static func makeChunks(
    payload: Data,
    maximumPacketSize: Int,
    messageID: UInt32 = UInt32.random(in: UInt32.min...UInt32.max)
  ) throws -> [Data] {
    let payloadCapacity = maximumPacketSize - headerSize
    guard payloadCapacity > 0 else { throw SyncChunkError.packetTooSmall }
    let count = max(1, Int(ceil(Double(payload.count) / Double(payloadCapacity))))
    guard count <= Int(UInt16.max) else { throw SyncChunkError.payloadTooLarge }

    return (0..<count).map { index in
      let start = index * payloadCapacity
      let end = min(start + payloadCapacity, payload.count)
      var packet = Data([magic, version])
      packet.append(contentsOf: bytes(messageID))
      packet.append(contentsOf: bytes(UInt16(index)))
      packet.append(contentsOf: bytes(UInt16(count)))
      if start < end { packet.append(payload[start..<end]) }
      return packet
    }
  }

  public static func decode(_ packet: Data) throws -> SyncChunk {
    guard packet.count >= headerSize else { throw SyncChunkError.packetTooSmall }
    let bytes = [UInt8](packet.prefix(headerSize))
    guard bytes[0] == magic, bytes[1] == version else { throw SyncChunkError.invalidHeader }
    let messageID =
      UInt32(bytes[2]) << 24 | UInt32(bytes[3]) << 16 | UInt32(bytes[4]) << 8
      | UInt32(bytes[5])
    let index = Int(UInt16(bytes[6]) << 8 | UInt16(bytes[7]))
    let count = Int(UInt16(bytes[8]) << 8 | UInt16(bytes[9]))
    guard count > 0, index < count else { throw SyncChunkError.invalidChunk }
    return SyncChunk(
      messageID: messageID,
      index: index,
      count: count,
      payload: packet.dropFirst(headerSize)
    )
  }

  private static func bytes(_ value: UInt32) -> [UInt8] {
    [
      UInt8(truncatingIfNeeded: value >> 24), UInt8(truncatingIfNeeded: value >> 16),
      UInt8(truncatingIfNeeded: value >> 8), UInt8(truncatingIfNeeded: value),
    ]
  }

  private static func bytes(_ value: UInt16) -> [UInt8] {
    [UInt8(truncatingIfNeeded: value >> 8), UInt8(truncatingIfNeeded: value)]
  }
}

public struct SyncChunkAssembler: Sendable {
  private var messageID: UInt32?
  private var expectedCount = 0
  private var chunks: [Int: Data] = [:]
  private var totalBytes = 0

  public init() {}

  public mutating func append(_ packet: Data, maximumPayloadSize: Int = 1_048_576) throws
    -> Data?
  {
    let chunk = try SyncChunkCodec.decode(packet)
    if messageID != chunk.messageID {
      messageID = chunk.messageID
      expectedCount = chunk.count
      chunks.removeAll(keepingCapacity: true)
      totalBytes = 0
    }
    guard chunk.count == expectedCount else { throw SyncChunkError.invalidChunk }

    if chunks[chunk.index] == nil {
      chunks[chunk.index] = chunk.payload
      totalBytes += chunk.payload.count
    }
    guard totalBytes <= maximumPayloadSize else {
      reset()
      throw SyncChunkError.payloadTooLarge
    }
    guard chunks.count == expectedCount else { return nil }

    var payload = Data()
    payload.reserveCapacity(totalBytes)
    for index in 0..<expectedCount {
      guard let chunkPayload = chunks[index] else { throw SyncChunkError.invalidChunk }
      payload.append(chunkPayload)
    }
    reset()
    return payload
  }

  private mutating func reset() {
    messageID = nil
    expectedCount = 0
    chunks.removeAll(keepingCapacity: true)
    totalBytes = 0
  }
}
