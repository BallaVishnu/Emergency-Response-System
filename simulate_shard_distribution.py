#!/usr/bin/env python3
"""Simulate the project's request-ID hashing locally; does not contact MongoDB/API."""

import argparse
import hashlib
import random


SHARD_COUNT = 3


def generate_request_id(rng):
    # Same visible format as EmergencyController.id("req-"): 12 hex characters.
    return f"req-{rng.getrandbits(48):012x}"


def shard_for(request_id):
    # Matches StorageCoordinator.shardFor: unsigned SHA-256 integer modulo 3.
    digest = hashlib.sha256(request_id.encode("utf-8")).digest()
    return int.from_bytes(digest, byteorder="big", signed=False) % SHARD_COUNT


def main():
    parser = argparse.ArgumentParser(
        description="Locally simulate random request IDs and their SHA-256 modulo-3 shard."
    )
    parser.add_argument(
        "--count",
        type=int,
        default=1000,
        help="number of random request IDs to simulate (default: 100000)",
    )
    parser.add_argument(
        "--samples",
        type=int,
        default=10,
        help="number of generated IDs to print as examples (default: 10; use 0 to hide)",
    )
    parser.add_argument(
        "--seed",
        type=int,
        help="optional random seed to reproduce the same simulation",
    )
    args = parser.parse_args()

    if args.count < 1 or args.samples < 0:
        parser.error("--count must be positive and --samples cannot be negative")

    rng = random.Random(args.seed)
    counts = [0] * SHARD_COUNT
    samples = []

    for index in range(args.count):
        request_id = generate_request_id(rng)
        shard = shard_for(request_id)
        counts[shard] += 1
        if index < args.samples:
            samples.append((request_id, shard))

    print(f"Simulated {args.count:,} random request IDs (no API or database writes).")
    print("Shard selection: unsigned_integer(SHA-256(request_id)) % 3")

    if samples:
        print("\nSample IDs:")
        for request_id, shard in samples:
            print(f"  {request_id} -> shard {shard}")

    print("\nDistribution:")
    for shard, count in enumerate(counts):
        print(f"  shard {shard}: {count:,} IDs ({count / args.count * 100:.2f}%)")


if __name__ == "__main__":
    main()
