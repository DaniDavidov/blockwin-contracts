// SPDX-License-Identifier: MIT
pragma solidity 0.8.24;

interface IWebsiteRegistry {
    function settle(bytes32 websiteId, address recipient) external;
}
