// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

import "forge-std/Script.sol";
import {Staking} from "../src/Staking.sol";
import {WebsiteRegistry} from "../src/WebsiteRegistry.sol";
import {RewardDistributor} from "../src/RewardDistributor.sol";
import {MockERC20} from "../src/mocks/MockERC20.sol";

contract Deploy is Script {
    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address owner = vm.envAddress("OWNER");
        address backendSigner = vm.envAddress("BACKEND_SIGNER");
        uint256 minStake = vm.envUint("MIN_STAKE");
        uint256 minWebsiteDeposit = vm.envUint("MIN_WEBSITE_DEPOSIT");

        vm.startBroadcast(pk);
        MockERC20 token = new MockERC20();
        Staking staking = new Staking(owner, backendSigner, address(token), minStake);
        WebsiteRegistry registry = new WebsiteRegistry(owner, address(token), minWebsiteDeposit);
        RewardDistributor distributor = new RewardDistributor(owner, backendSigner, address(token), address(registry));
        registry.setSettler(address(distributor));
        vm.stopBroadcast();

        console2.log("MockERC20 deployed:", address(token));
        console2.log("Staking deployed:", address(staking));
        console2.log("WebsiteRegistry deployed:", address(registry));
        console2.log("RewardDistributor deployed:", address(distributor));
    }
}
