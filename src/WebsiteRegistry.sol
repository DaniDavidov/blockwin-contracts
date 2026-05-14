// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

contract WebsiteRegistry is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    struct WebsiteDeposit {
        address owner;
        uint256 amount;
        bool active;
    }

    event RewardDeposited(address indexed owner, bytes32 indexed platformId, uint256 amount);
    event WebsiteSettled(bytes32 indexed platformId, uint256 amount, address indexed recipient);
    event MinDepositAmountUpdated(uint256 newAmount);
    event SettlerUpdated(address indexed settler);

    error BelowMinDeposit(uint256 provided, uint256 minimum);
    error WebsiteAlreadyActive(bytes32 platformId);
    error WebsiteNotActive(bytes32 platformId);
    error NotSettler();
    error ZeroAddress();

    IERC20 public immutable token;
    uint256 public minDepositAmount;
    address public settler;
    mapping(bytes32 => WebsiteDeposit) public deposits;

    modifier onlySettler() {
        if (msg.sender != settler) {
            revert NotSettler();
        }
        _;
    }

    constructor(address _owner, address _token, uint256 _minDepositAmount) Ownable(_owner) {
        if (_token == address(0)) revert ZeroAddress();
        token = IERC20(_token);
        minDepositAmount = _minDepositAmount;
    }

    function deposit(bytes32 platformId, uint256 amount) external nonReentrant {
        if (amount < minDepositAmount) revert BelowMinDeposit(amount, minDepositAmount);
        if (deposits[platformId].active) revert WebsiteAlreadyActive(platformId);

        token.safeTransferFrom(msg.sender, address(this), amount);
        deposits[platformId] = WebsiteDeposit({owner: msg.sender, amount: amount, active: true});

        emit RewardDeposited(msg.sender, platformId, amount);
    }

    /// @dev Called by the settler (RewardDistributor) when a Merkle root is published for an epoch.
    ///      Transfers the locked deposit to `recipient` and resets the website to inactive,
    ///      allowing the owner to deposit again for the next validation epoch.
    function settle(bytes32 websiteId, address recipient) onlySettler external {
        WebsiteDeposit storage d = deposits[websiteId];
        if (!d.active) revert WebsiteNotActive(websiteId);

        uint256 amount = d.amount;
        delete deposits[websiteId];

        token.safeTransfer(recipient, amount);

        emit WebsiteSettled(websiteId, amount, recipient);
    }

    function setSettler(address _settler) external onlyOwner {
        if (_settler == address(0)) revert ZeroAddress();
        settler = _settler;
        emit SettlerUpdated(_settler);
    }

    function setMinDepositAmount(uint256 amount) external onlyOwner {
        minDepositAmount = amount;
        emit MinDepositAmountUpdated(amount);
    }
}
