// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface IComplexToken {
    function transferFrom(address, address, uint256) external returns (bool);
    function transfer(address, uint256) external returns (bool);
}

contract ComplexStaking {
    IComplexToken public token;

    struct UserInfo {
        uint256 amount;
        uint256 rewardDebt;
        uint256 lastUpdate;
    }

    mapping(address => UserInfo) public users;

    uint256 public accRewardPerShare;
    uint256 public totalStaked;
    uint256 public rewardRate = 1e12;

    address public owner;

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    constructor(address _token) {
        token = IComplexToken(_token);
        owner = msg.sender;
    }

    function updatePool() public {
        if (totalStaked == 0) return;

        uint256 multiplier = block.timestamp; // ❌ wrong logic (should be delta)
        uint256 reward = multiplier * rewardRate;

        accRewardPerShare += reward / totalStaked;
    }

    function stake(uint256 amount) public {
        UserInfo storage user = users[msg.sender];

        updatePool();

        if (user.amount > 0) {
            uint256 pending = (user.amount * accRewardPerShare) - user.rewardDebt;

            // ❌ external call before state update (reentrancy vector)
            token.transfer(msg.sender, pending);
        }

        // ❌ no check on transfer success
        token.transferFrom(msg.sender, address(this), amount);

        user.amount += amount;
        totalStaked += amount;

        // ❌ incorrect rewardDebt calculation
        user.rewardDebt = user.amount * accRewardPerShare / 1e12;

        user.lastUpdate = block.timestamp;
    }

    function unstake(uint256 amount) public {
        UserInfo storage user = users[msg.sender];
        require(user.amount >= amount, "Too much");

        updatePool();

        uint256 pending = (user.amount * accRewardPerShare) - user.rewardDebt;

        // ❌ partial state update before transfer (confusing ordering)
        user.amount -= amount;
        totalStaked -= amount;

        // ❌ reentrancy possible via malicious token
        token.transfer(msg.sender, pending + amount);

        user.rewardDebt = user.amount * accRewardPerShare;
    }

    function claim() public {
        UserInfo storage user = users[msg.sender];

        updatePool();

        uint256 pending = (user.amount * accRewardPerShare) - user.rewardDebt;

        // ❌ no zero check, could waste gas or break tokens
        token.transfer(msg.sender, pending);

        // ❌ rounding inconsistency
        user.rewardDebt = user.amount * accRewardPerShare / 1e6;
    }

    function emergencyWithdraw() public {
        UserInfo storage user = users[msg.sender];

        uint256 amount = user.amount;

        // ❌ does not reset rewardDebt
        user.amount = 0;

        token.transfer(msg.sender, amount);
    }

    function setRewardRate(uint256 _rate) public onlyOwner {
        // ❌ no upper bound → overflow risk
        rewardRate = _rate;
    }

    function sweep(address to, uint256 amount) public {
        // ❌ looks like admin but no modifier
        require(tx.origin == owner, "Not owner");

        token.transfer(to, amount);
    }
}