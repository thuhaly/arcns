// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/// @title ArcNS — Arc Name Service
/// @notice Register .arc domains, resolve to wallet addresses, store text records.
///         Payment in USDC. Each domain is an ERC-721 NFT.
contract ArcNS is ERC721, Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    // ═══════════════════════════════════════════
    //  Types
    // ═══════════════════════════════════════════

    struct Domain {
        address owner;
        uint256 expires;
        address resolvedAddr;  // 0 = not set
        mapping(string => string) texts;
        string[] textKeys;
    }

    // ═══════════════════════════════════════════
    //  State
    // ═══════════════════════════════════════════

    IERC20 public immutable usdc;
    uint256 public registrationFee;    // in USDC (6 decimals)
    uint256 public yearlyRenewalFee;   // in USDC (6 decimals)
    uint256 public constant MIN_NAME_LENGTH = 3;
    uint256 public constant MAX_NAME_LENGTH = 63;
    uint256 public constant YEAR = 365 days;
    uint256 public constant GRACE_PERIOD = 90 days;
    uint256 public constant MIN_YEARS = 1;
    uint256 public constant MAX_YEARS = 10;

    uint256 private _tokenIdCounter;
    mapping(bytes32 => Domain) private _domains;
    mapping(bytes32 => uint256) private _nameToTokenId;

    // ═══════════════════════════════════════════
    //  Events
    // ═══════════════════════════════════════════

    event DomainRegistered(
        string indexed name,
        bytes32 indexed node,
        address indexed owner,
        uint256 tokenId,
        uint256 expires
    );
    event DomainRenewed(string indexed name, bytes32 indexed node, uint256 newExpires);
    event AddressSet(string indexed name, bytes32 indexed node, address indexed addr);
    event TextSet(string indexed name, bytes32 indexed node, string key, string value);
    event DomainTransferred(string indexed name, bytes32 indexed node, address from, address to);
    event FeesUpdated(uint256 registrationFee, uint256 yearlyRenewalFee);

    // ═══════════════════════════════════════════
    //  Errors
    // ═══════════════════════════════════════════

    error NameNotAvailable();
    error InvalidName(string reason);
    error InvalidDuration();
    error NotOwner();
    error DomainExpired();
    error ZeroAddress();
    error InsufficientAllowance();
    error TransferFailed();

    // ═══════════════════════════════════════════
    //  Constructor
    // ═══════════════════════════════════════════

    constructor(
        address _usdc,
        uint256 _registrationFee,
        uint256 _yearlyRenewalFee
    ) ERC721("Arc Name Service", "ARCNS") Ownable(msg.sender) {
        if (_usdc == address(0)) revert ZeroAddress();
        usdc = IERC20(_usdc);
        registrationFee = _registrationFee;
        yearlyRenewalFee = _yearlyRenewalFee;
    }

    // ═══════════════════════════════════════════
    //  Core: Register Domain
    // ═══════════════════════════════════════════

    /// @notice Register a new .arc domain.
    /// @param name  Domain name without .arc suffix (e.g. "anout")
    /// @param owner Address that will own the domain
    /// @param durationYears Registration duration (1–10 years)
    /// @return tokenId The NFT token ID
    function register(
        string calldata name,
        address owner,
        uint256 durationYears
    ) external nonReentrant returns (uint256 tokenId) {
        _validateName(name);
        if (durationYears < MIN_YEARS || durationYears > MAX_YEARS) revert InvalidDuration();
        if (owner == address(0)) revert ZeroAddress();

        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];

        // Only allow reregistration if expired past grace period
        if (domain.owner != address(0)) {
            if (domain.expires + GRACE_PERIOD > block.timestamp) revert NameNotAvailable();
            // Release old token → burn then mint new
            _burn(_nameToTokenId[node]);
            delete _nameToTokenId[node];
        }

        uint256 totalFee = registrationFee + (yearlyRenewalFee * durationYears);
        usdc.safeTransferFrom(msg.sender, address(this), totalFee);

        tokenId = ++_tokenIdCounter;
        _safeMint(owner, tokenId);

        domain.owner = owner;
        domain.expires = block.timestamp + (durationYears * YEAR);
        _nameToTokenId[node] = tokenId;

        emit DomainRegistered(name, node, owner, tokenId, domain.expires);
    }

    // ═══════════════════════════════════════════
    //  Core: Renew Domain
    // ═══════════════════════════════════════════

    /// @notice Renew an existing domain.
    function renew(string calldata name, uint256 durationYears) external nonReentrant {
        _validateName(name);
        if (durationYears < MIN_YEARS || durationYears > MAX_YEARS) revert InvalidDuration();

        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        if (domain.owner == address(0)) revert NameNotAvailable();
        if (domain.owner != msg.sender) revert NotOwner();

        uint256 fee = yearlyRenewalFee * durationYears;
        usdc.safeTransferFrom(msg.sender, address(this), fee);

        // Extend from current expiry (or now if expired but within grace)
        uint256 base = domain.expires > block.timestamp ? domain.expires : block.timestamp;
        domain.expires = base + (durationYears * YEAR);

        emit DomainRenewed(name, node, domain.expires);
    }

    // ═══════════════════════════════════════════
    //  Resolver: Set Address
    // ═══════════════════════════════════════════

    /// @notice Set the resolved wallet address for a domain.
    function setAddr(string calldata name, address addr) external {
        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        _requireOwner(domain);
        if (addr == address(0)) revert ZeroAddress();

        domain.resolvedAddr = addr;
        emit AddressSet(name, node, addr);
    }

    // ═══════════════════════════════════════════
    //  Resolver: Text Records
    // ═══════════════════════════════════════════

    /// @notice Set a text record (email, url, avatar, twitter, etc.)
    function setText(string calldata name, string calldata key, string calldata value) external {
        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        _requireOwner(domain);

        bool isNew = bytes(domain.texts[key]).length == 0;
        domain.texts[key] = value;
        if (isNew) {
            domain.textKeys.push(key);
        }

        emit TextSet(name, node, key, value);
    }

    // ═══════════════════════════════════════════
    //  Transfer Domain
    // ═══════════════════════════════════════════

    /// @notice Transfer domain ownership to another address.
    function transferDomain(string calldata name, address to) external {
        if (to == address(0)) revert ZeroAddress();

        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        if (domain.owner != msg.sender) revert NotOwner();

        uint256 tokenId = _nameToTokenId[node];
        address prevOwner = domain.owner;
        domain.owner = to;

        _transfer(prevOwner, to, tokenId);

        emit DomainTransferred(name, node, prevOwner, to);
    }

    // ═══════════════════════════════════════════
    //  Views
    // ═══════════════════════════════════════════

    /// @notice Resolve a domain to its wallet address.
    /// @param name Full name without .arc suffix
    /// @return addr The resolved address (0 if not set or expired)
    function resolve(string calldata name) external view returns (address addr) {
        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        if (domain.owner == address(0) || domain.expires < block.timestamp) return address(0);
        return domain.resolvedAddr;
    }

    /// @notice Check if a domain is available for registration.
    function available(string calldata name) external view returns (bool) {
        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        if (domain.owner == address(0)) return true;
        return domain.expires + GRACE_PERIOD <= block.timestamp;
    }

    /// @notice Get the text record for a domain.
    function getText(string calldata name, string calldata key) external view returns (string memory) {
        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        return domain.texts[key];
    }

    /// @notice Get all text record keys for a domain.
    function getTextKeys(string calldata name) external view returns (string[] memory) {
        bytes32 node = _namehash(name);
        Domain storage domain = _domains[node];
        return domain.textKeys;
    }

    /// @notice Get domain info.
    function domainInfo(string calldata name)
        external
        view
        returns (address owner, uint256 expires, address resolvedAddr, uint256 tokenId)
    {
        bytes32 node = _namehash(name);
        Domain storage d = _domains[node];
        return (d.owner, d.expires, d.resolvedAddr, _nameToTokenId[node]);
    }

    /// @notice Compute the namehash for a domain name.
    function namehash(string calldata name) public pure returns (bytes32) {
        return _namehash(name);
    }

    /// @notice Check if domain's owner matches caller.
    function isOwner(string calldata name, address addr) external view returns (bool) {
        return _domains[_namehash(name)].owner == addr;
    }

    /// @notice Get total supply of registered domains.
    function totalSupply() external view returns (uint256) {
        return _tokenIdCounter;
    }

    // ═══════════════════════════════════════════
    //  Admin
    // ═══════════════════════════════════════════

    /// @notice Owner can update fees.
    function setFees(uint256 _registrationFee, uint256 _yearlyRenewalFee) external onlyOwner {
        registrationFee = _registrationFee;
        yearlyRenewalFee = _yearlyRenewalFee;
        emit FeesUpdated(_registrationFee, _yearlyRenewalFee);
    }

    /// @notice Owner can withdraw accumulated USDC fees.
    function withdrawFees(address to) external onlyOwner {
        if (to == address(0)) revert ZeroAddress();
        uint256 balance = usdc.balanceOf(address(this));
        usdc.safeTransfer(to, balance);
    }

    // ═══════════════════════════════════════════
    //  Internal
    // ═══════════════════════════════════════════

    /// @dev Require msg.sender is domain owner & domain not expired.
    function _requireOwner(Domain storage domain) internal view {
        if (domain.owner != msg.sender) revert NotOwner();
        if (domain.expires < block.timestamp) revert DomainExpired();
    }

    /// @dev Validate domain name: 3-63 chars, alphanumeric + hyphens only.
    function _validateName(string calldata name) internal pure {
        bytes memory b = bytes(name);
        uint256 len = b.length;

        if (len < MIN_NAME_LENGTH) revert InvalidName("too short (min 3)");
        if (len > MAX_NAME_LENGTH) revert InvalidName("too long (max 63)");

        for (uint256 i = 0; i < len; i++) {
            bytes1 c = b[i];
            bool isLower = (c >= 0x61 && c <= 0x7A); // a-z
            bool isDigit = (c >= 0x30 && c <= 0x39); // 0-9
            bool isHyphen = c == 0x2D;                // -

            if (!isLower && !isDigit && !isHyphen) {
                revert InvalidName("only lowercase a-z, 0-9, -");
            }
        }

        if (b[0] == 0x2D || b[len - 1] == 0x2D) {
            revert InvalidName("cannot start or end with hyphen");
        }
    }

    /// @dev ENS-compatible namehash: keccak256 of each label.
    function _namehash(string memory name) internal pure returns (bytes32) {
        return keccak256(abi.encodePacked(bytes32(0), keccak256(bytes(name))));
    }
}
