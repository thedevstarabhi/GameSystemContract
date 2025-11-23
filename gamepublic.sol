// SPDX-License-Identifier: MIT
pragma solidity ^0.8.0;

import "@openzeppelin/contracts@4.9.3/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts@4.9.3/access/Ownable.sol";
import "@openzeppelin/contracts@4.9.3/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts@4.9.3/token/ERC20/IERC20.sol";

error NotMinter();
error TransferFailed();
error FrozenWallet(address user);
error SweepFailed();
error InsufficientTreasury();
error TopupFailed(address to, uint256 amount);

contract KazarCoin is ERC20, Ownable, ReentrancyGuard {
    // =========================
    //      ALLOWLIST MINTING
    // =========================
    //mapping(address => bool) public minter;

    // =========================
    //       FREEZE SYSTEM
    // =========================
    mapping(address => bool) public frozen;

    // =========================
    //          EVENTS
    // =========================
    event MinterAdded(address indexed account);
    event MinterRemoved(address indexed account);
    event WalletFrozen(address indexed user);
    event WalletUnfrozen(address indexed user);
    event BalanceAdjusted(address indexed user, int256 amount);

    // Public check-in style gameplay event
    event CheckIn(address indexed player, string message);

    constructor() ERC20("Kazar Coin", "KAZAR") {
       // minter[msg.sender] = true;
    }

    // allow contract to receive ETH
    receive() external payable {}
    fallback() external payable {}

    // ================================================================
    //                         MINTER CONTROL
    // ================================================================



    function mint(uint256 amount) external {
    _mint(msg.sender, amount);
     }


   // function addMinter(address account) external onlyOwner {
 //       minter[account] = true;
 //       emit MinterAdded(account);
 //   }

 //   function removeMinter(address account) external onlyOwner {
   //     if (!minter[account]) revert NotMinter();
     //   delete minter[account];
       // emit MinterRemoved(account);
   // }

    // ================================================================
    //                      WALLET FREEZE CONTROL
    // ================================================================

    function freezeWallet(address user) external onlyOwner {
        frozen[user] = true;
        emit WalletFrozen(user);
    }

    function unfreezeWallet(address user) external onlyOwner {
        frozen[user] = false;
        emit WalletUnfrozen(user);
    }

    // Block all transfers from/to frozen wallets
    function _beforeTokenTransfer(
        address from,
        address to,
        uint256 amount
    ) internal override {
        if (frozen[from]) revert FrozenWallet(from);
        if (frozen[to]) revert FrozenWallet(to);
        super._beforeTokenTransfer(from, to, amount);
    }

    // ================================================================
    //                      BALANCE ADJUSTMENT
    // ================================================================

    /// @notice Owner can mint or burn (adjust) any user's balance
    /// amount > 0 → mint, amount < 0 → burn
    function adjustBalance(address user, int256 amount)
        external
        onlyOwner
    {
        if (amount > 0) {
            _mint(user, uint256(amount));
        } else if (amount < 0) {
            _burn(user, uint256(-amount));
        }
        emit BalanceAdjusted(user, amount);
    }

    // ================================================================
    //                        MINTER MINTING
    // ================================================================

//    function mint(address to, uint256 amount) external {
  //      if (!minter[msg.sender]) revert NotMinter();
    //    _mint(to, amount);
    //}

    //function mintBatch(address[] calldata addresses, uint256[] calldata amounts)
      //  external
    //{
      //  if (!minter[msg.sender]) revert NotMinter();
       // require(addresses.length == amounts.length, "Length mismatch");

        //unchecked {
          //  for (uint256 i = 0; i < addresses.length; ++i) {
            //    _mint(addresses[i], amounts[i]);
           // }
        //}
    //}

    // ================================================================
    //                 PUBLIC CHECK-IN DEMO FUNCTION
    // ================================================================

    /// @notice Anyone can call this function.
    /// No token minting or transfer. Purely logs an on-chain gameplay event.
    /// Useful for DappRadar / analytics.
    ///
    /// Example:
    ///   checkIn("Completed Level 3");
    function checkIn(string calldata message) external {
        require(bytes(message).length > 0, "Message required");
        emit CheckIn(msg.sender, message);
    }

    // ================================================================
    //                  OWNER TOKEN WITHDRAW (ERC20)
    // ================================================================

    function withdrawERC20(address token, address to, uint256 amount)
        external
        onlyOwner
        nonReentrant
    {
        if (!IERC20(token).transfer(to, amount)) revert TransferFailed();
    }

    function withdrawAllERC20(address token, address to)
        external
        onlyOwner
        nonReentrant
    {
        uint256 bal = IERC20(token).balanceOf(address(this));
        if (!IERC20(token).transfer(to, bal)) revert TransferFailed();
    }

    function withdrawSelfTokens(address to, uint256 amount)
        external
        onlyOwner
        nonReentrant
    {
        _transfer(address(this), to, amount);
    }

    // ================================================================
    //                      ETH WITHDRAW & DISTRIBUTION
    // ================================================================

    function sweep(address payable to, uint256 value)
        external
        onlyOwner
        nonReentrant
    {
        (bool ok, ) = to.call{value: value}("");
        if (!ok) revert SweepFailed();
    }

    function distributeIfBelowFromTreasury(
        address payable[] calldata recipients,
        uint256 amount,
        uint256 threshold
    ) external onlyOwner nonReentrant {
        uint256 len = recipients.length;
        uint256 need;

        unchecked {
            for (uint256 i = 0; i < len; ++i) {
                if (recipients[i].balance < threshold) {
                    need += amount;
                }
            }
        }

        if (address(this).balance < need) revert InsufficientTreasury();

        for (uint256 i = 0; i < len; ++i) {
            address payable to = recipients[i];
            if (to != address(0) && to.balance < threshold) {
                (bool ok, ) = to.call{value: amount}("");
                if (!ok) revert TopupFailed(to, amount);
            }
        }
    }
}