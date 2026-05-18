// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {MerkleProof} from "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IWebsiteRegistry} from "./interfaces/IWebsiteRegistry.sol";

contract RewardDistributor is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    event RootPublished(bytes32 indexed platformId, uint256 indexed epoch, bytes32 root);
    event RewardClaimed(address indexed validator, bytes32 indexed platformId, uint256 indexed epoch, uint256 amount);
    event BackendSignerChanged(address indexed oldBackendSigner, address indexed newBackendSigner);

    error ZeroAddress();
    error ZeroRoot();
    error RootNotPublished(bytes32 platformId, uint256 epoch);
    error AlreadyClaimed(address validator, bytes32 platformId, uint256 epoch);
    error NotBackendSigner();
    error InvalidProof();

    IERC20 public immutable token;
    IWebsiteRegistry public immutable registry;

    // platformId => epoch => merkle root
    mapping(bytes32 => mapping(uint256 => bytes32)) public merkleRoots;
    // platformId => epoch => validator => claimed
    mapping(bytes32 => mapping(uint256 => mapping(address => bool))) public claimed;

    address public backendSigner;

    modifier onlyBackendSigner() {
        if (msg.sender != backendSigner) {
            revert NotBackendSigner();
        }
        _;
    }

    constructor(address _owner, address _backendSigner, address _token, address _registry) Ownable(_owner) {
        if (_token == address(0)) revert ZeroAddress();
        if (_registry == address(0)) revert ZeroAddress();
        backendSigner = _backendSigner;
        token = IERC20(_token);
        registry = IWebsiteRegistry(_registry);
    }

    /// @dev Settles the website deposit into this contract and records the Merkle root for the epoch.
    ///      The website's active status is reset, allowing the owner to deposit again for the next epoch.
    function publishRoot(bytes32 platformId, uint256 epoch, bytes32 root) external onlyBackendSigner {
        if (root == bytes32(0)) revert ZeroRoot();
        registry.settle(platformId, address(this));
        merkleRoots[platformId][epoch] = root;
        emit RootPublished(platformId, epoch, root);
    }

    function claimReward(bytes32 platformId, uint256 epoch, uint256 amount, bytes32[] calldata proof)
        external
        nonReentrant
    {
        bytes32 root = merkleRoots[platformId][epoch];
        if (root == bytes32(0)) revert RootNotPublished(platformId, epoch);
        if (claimed[platformId][epoch][msg.sender]) revert AlreadyClaimed(msg.sender, platformId, epoch);

        bytes32 leaf = keccak256(bytes.concat(keccak256(abi.encode(msg.sender, platformId, epoch, amount))));
        if (!MerkleProof.verifyCalldata(proof, root, leaf)) revert InvalidProof();

        claimed[platformId][epoch][msg.sender] = true;
        token.safeTransfer(msg.sender, amount);

        emit RewardClaimed(msg.sender, platformId, epoch, amount);
    }

    function setBackendSigner(address _backendSigner) external onlyOwner {
        address oldBackendSigner = backendSigner;
        backendSigner = _backendSigner;
        emit BackendSignerChanged(oldBackendSigner, _backendSigner);
    }
}
