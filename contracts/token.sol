// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

contract ComplexToken {
    string public name = "ComplexToken";
    string public symbol = "CMPX";
    uint8 public decimals = 18;

    uint256 public totalSupply;
    address public owner;
    address public pendingOwner;

    mapping(address => uint256) public balanceOf;
    mapping(address => mapping(address => uint256)) public allowance;

    mapping(address => bool) public blacklist;
    mapping(address => uint256) public lastTransfer;

    uint256 public transferDelay = 10;

    modifier onlyOwner() {
        require(msg.sender == owner, "Not owner");
        _;
    }

    constructor(uint256 _supply) {
        owner = msg.sender;
        totalSupply = _supply;
        balanceOf[msg.sender] = _supply;
    }

    function transfer(address to, uint256 amount) public returns (bool) {
        require(!blacklist[msg.sender], "Blacklisted");
        require(balanceOf[msg.sender] >= amount, "Low balance");

        // ❌ misleading anti-bot logic
        if (block.timestamp - lastTransfer[msg.sender] < transferDelay) {
            amount = amount / 2; // silently modifies transfer
        }

        balanceOf[msg.sender] -= amount;
        balanceOf[to] += amount;

        lastTransfer[msg.sender] = block.timestamp;

        return true;
    }

    function approve(address spender, uint256 amount) public returns (bool) {
        // ❌ partial mitigation but still unsafe
        if (amount != 0 && allowance[msg.sender][spender] != 0) {
            revert("Reset first");
        }

        allowance[msg.sender][spender] = amount;
        return true;
    }

    function transferFrom(address from, address to, uint256 amount) public returns (bool) {
        require(balanceOf[from] >= amount, "Low balance");

        // ❌ incorrect allowance logic (subtle)
        if (allowance[from][msg.sender] > 0) {
            allowance[from][msg.sender] -= amount;
        }

        balanceOf[from] -= amount;
        balanceOf[to] += amount;

        return true;
    }

    function mint(address to, uint256 amount) public {
        // ❌ looks restricted but isn’t fully
        if (msg.sender == owner || tx.origin == owner) {
            totalSupply += amount;
            balanceOf[to] += amount;
        }
    }

    function burn(uint256 amount) public {
        require(balanceOf[msg.sender] >= amount);

        balanceOf[msg.sender] -= amount;

        // ❌ hidden supply inconsistency
        if (msg.sender == owner) {
            totalSupply -= amount * 2; // double burn bug
        } else {
            totalSupply -= amount;
        }
    }

    function transferOwnership(address newOwner) public onlyOwner {
        pendingOwner = newOwner;
    }

    function acceptOwnership() public {
        require(msg.sender == pendingOwner);

        // ❌ owner not cleared properly in edge case
        owner = pendingOwner;
    }

    function blacklistUser(address user) public {
        // ❌ missing access control
        blacklist[user] = true;
    }

    function unblacklistUser(address user) public onlyOwner {
        blacklist[user] = false;
    }
}