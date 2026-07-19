// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

/**
 * @title AstraCommand
 * @author zrt219
 * @notice The ASTRA-2100 Command Center Smart Contract. It manages on-chain cartographic state,
 * registers autonomous surveyor nodes, records deterministic voxel terrain hashes,
 * and tracks discovered geographical/bathymetric anomalies.
 */
contract AstraCommand {

    struct SurveyorNode {
        uint256 id;
        string name;
        address operator;
        bool isActive;
        uint256 lastScanTimestamp;
        uint256 totalVoxelSegmentsMapped;
    }

    struct TerrainSegment {
        uint256 segmentId;
        string coordinateSector; // e.g., "MARIANA-SEC-4" or "OLYMPUS-SEC-9"
        string voxelHash;        // Cryptographic state hash of the scanned voxel grid segment
        uint256 timestamp;
        uint256 surveyorId;
    }

    struct Anomaly {
        uint256 id;
        string sector;
        string classification; // e.g., "Hydrothermal Vent", "Subduction Cave System", "Fumarole"
        int256 latitudeE6;     // Decimal latitude multiplied by 1e6
        int256 longitudeE6;    // Decimal longitude multiplied by 1e6
        string depthOrElevation; // string representation of elevation/depth e.g., "-10994m"
        string metadataCID;    // IPFS/Arweave content identifier for raw scan telemetry
    }

    address public owner;
    uint256 public surveyorCount;
    uint256 public segmentCount;
    uint256 public anomalyCount;

    mapping(uint256 => SurveyorNode) public surveyors;
    mapping(uint256 => TerrainSegment) public terrainSegments;
    mapping(uint256 => Anomaly) public anomalies;
    mapping(address => uint256) public operatorToSurveyorId;

    // Custom errors for gas efficiency
    error NotContractOwner();
    error ZeroAddressOperator();
    error SurveyorNodeNotActive();
    error UnauthorizedOperator();
    error SurveyorAlreadyExistsForOperator();

    event SurveyorRegistered(uint256 indexed surveyorId, string name, address indexed operator);
    event SurveyorStatusUpdated(uint256 indexed surveyorId, bool isActive);
    event TerrainHashStored(uint256 indexed segmentId, string coordinateSector, string voxelHash, uint256 indexed surveyorId);
    event AnomalyLogged(uint256 indexed anomalyId, string sector, string classification, string depthOrElevation);
    event OwnershipTransferred(address indexed previousOwner, address indexed newOwner);

    modifier onlyOwner() {
        if (msg.sender != owner) {
            revert NotContractOwner();
        }
        _;
    }

    modifier onlyActiveSurveyor() {
        uint256 surveyorId = operatorToSurveyorId[msg.sender];
        if (surveyorId == 0 || !surveyors[surveyorId].isActive) {
            revert SurveyorNodeNotActive();
        }
        _;
    }

    constructor() {
        owner = msg.sender;
    }

    /**
     * @notice Registers a new autonomous surveyor node.
     * @param _name Name of the surveyor node.
     * @param _operator Address of the surveyor's autonomous edge operator wallet.
     */
    function registerSurveyor(string calldata _name, address _operator) external onlyOwner {
        if (_operator == address(0)) {
            revert ZeroAddressOperator();
        }
        if (operatorToSurveyorId[_operator] != 0) {
            revert SurveyorAlreadyExistsForOperator();
        }

        surveyorCount++;
        surveyors[surveyorCount] = SurveyorNode({
            id: surveyorCount,
            name: _name,
            operator: _operator,
            isActive: true,
            lastScanTimestamp: block.timestamp,
            totalVoxelSegmentsMapped: 0
        });

        operatorToSurveyorId[_operator] = surveyorCount;

        emit SurveyorRegistered(surveyorCount, _name, _operator);
    }

    /**
     * @notice Updates the activation status of a surveyor node.
     * @param _surveyorId The ID of the surveyor node.
     * @param _isActive The new active status.
     */
    function setSurveyorStatus(uint256 _surveyorId, bool _isActive) external onlyOwner {
        if (_surveyorId == 0 || _surveyorId > surveyorCount) {
            revert UnauthorizedOperator();
        }
        surveyors[_surveyorId].isActive = _isActive;
        emit SurveyorStatusUpdated(_surveyorId, _isActive);
    }

    /**
     * @notice Records a deterministic voxel grid terrain segment state hash.
     * @param _sector Coordinate or partition ID of the spatial sector.
     * @param _voxelHash IPFS/swarm multi-hash representing the physical terrain segment.
     */
    function storeTerrainSegment(string calldata _sector, string calldata _voxelHash) external onlyActiveSurveyor {
        uint256 surveyorId = operatorToSurveyorId[msg.sender];

        segmentCount++;
        terrainSegments[segmentCount] = TerrainSegment({
            segmentId: segmentCount,
            coordinateSector: _sector,
            voxelHash: _voxelHash,
            timestamp: block.timestamp,
            surveyorId: surveyorId
        });

        surveyors[surveyorId].lastScanTimestamp = block.timestamp;
        surveyors[surveyorId].totalVoxelSegmentsMapped++;

        emit TerrainHashStored(segmentCount, _sector, _voxelHash, surveyorId);
    }

    /**
     * @notice Logs a newly discovered bathymetric or geological anomaly.
     * @param _sector Coordinate or partition ID of the spatial sector.
     * @param _classification The category of the anomaly.
     * @param _latitudeE6 Decimal latitude of the discovery multiplied by 1e6.
     * @param _longitudeE6 Decimal longitude of the discovery multiplied by 1e6.
     * @param _depthOrElevation Measured depth/elevation of the anomaly (e.g. "-10994m").
     * @param _metadataCID Decentralized metadata link containing high-res 3D point cloud telemetry.
     */
    function logAnomaly(
        string calldata _sector,
        string calldata _classification,
        int256 _latitudeE6,
        int256 _longitudeE6,
        string calldata _depthOrElevation,
        string calldata _metadataCID
    ) external onlyActiveSurveyor {
        anomalyCount++;
        anomalies[anomalyCount] = Anomaly({
            id: anomalyCount,
            sector: _sector,
            classification: _classification,
            latitudeE6: _latitudeE6,
            longitudeE6: _longitudeE6,
            depthOrElevation: _depthOrElevation,
            metadataCID: _metadataCID
        });

        emit AnomalyLogged(anomalyCount, _sector, _classification, _depthOrElevation);
    }

    /**
     * @notice Transfers ownership of the command contract to a new commander.
     * @param _newOwner Address of the new contract owner.
     */
    function transferOwnership(address _newOwner) external onlyOwner {
        if (_newOwner == address(0)) {
            revert ZeroAddressOperator();
        }
        address oldOwner = owner;
        owner = _newOwner;
        emit OwnershipTransferred(oldOwner, _newOwner);
    }

    /**
     * @notice Returns surveyor details by ID.
     */
    function getSurveyor(uint256 _id) external view returns (SurveyorNode memory) {
        return surveyors[_id];
    }

    /**
     * @notice Returns detailed terrain segment scan state by ID.
     */
    function getTerrainSegment(uint256 _id) external view returns (TerrainSegment memory) {
        return terrainSegments[_id];
    }

    /**
     * @notice Returns complete details of a logged anomaly by ID.
     */
    function getAnomaly(uint256 _id) external view returns (Anomaly memory) {
        return anomalies[_id];
    }
}
