// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract Staking is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    event Deposit(address indexed validator, uint256 indexed amount, uint256 timestamp);
    event Withdrawal(address indexed validator, uint256 amount);
    event BackendSignerUpdated(address indexed signer);

    error InsufficientStake();
    error NothingToUnstake();
    error InvalidSignature();
    error ZeroAddress();

    IERC20 public token;
    uint256 public minDepositAmount;
    address public backendSigner;
    mapping(address => uint256) public validatorStakes;
    mapping(address => uint256) public unstakeNonces;

    constructor(address _owner, address _backendSigner, address _token, uint256 _minDepositAmount) Ownable(_owner) {
        backendSigner = _backendSigner;
        token = IERC20(_token);
        minDepositAmount = _minDepositAmount;
    }

    function stake(uint256 amount) external nonReentrant {
        if (amount < minDepositAmount) {
            revert InsufficientStake();
        }
        token.safeTransferFrom(msg.sender, address(this), amount);
        validatorStakes[msg.sender] = amount;

        emit Deposit(msg.sender, amount, block.timestamp);
    }

    function unstake(uint256 amount, bytes calldata signature) external nonReentrant {
        if (validatorStakes[msg.sender] == 0) revert NothingToUnstake();

        bytes32 messageHash =
            keccak256(abi.encodePacked(msg.sender, amount, unstakeNonces[msg.sender], block.chainid, address(this)));
        bytes32 ethHash = MessageHashUtils.toEthSignedMessageHash(messageHash);
        address recovered = ECDSA.recoverCalldata(ethHash, signature);
        if (recovered != backendSigner) revert InvalidSignature();

        unstakeNonces[msg.sender]++;
        validatorStakes[msg.sender] -= amount;
        token.safeTransfer(msg.sender, amount);

        emit Withdrawal(msg.sender, amount);
    }

    function setBackendSigner(address signer) external onlyOwner {
        if (signer == address(0)) revert ZeroAddress();
        backendSigner = signer;
        emit BackendSignerUpdated(signer);
    }

    function setMinStakeAmount(uint256 amount) external onlyOwner {
        minDepositAmount = amount;
    }
}
