#!/usr/bin/env python
import argparse
import re
import os
import sys
import pysam.samtools

VERSION = "2.0.0"


class InvalidDataError(Exception):
    """Raised when data provided is in an invalid format."""

    def __init__(self, message="Invalid data provided"):
        super().__init__(message)


def id_pattern(sample_id):
    """
    Regex matching sample_id as a whole token: not glued to other letters or
    digits, so it can be delimited by '_', '.', '-', ':', '/', a tab, or the
    start/end of the value. This keeps old ID "S1" from matching inside
    "S10_L1", or a numeric old ID "1" from matching inside a lane "L001".
    :param sample_id: The sample ID to match
    """
    return re.compile(r"(?<![A-Za-z0-9])" + re.escape(sample_id) + r"(?![A-Za-z0-9])")


def replace_id(text, old_id, new_id):
    """
    Replace every whole-token occurrence of old_id with new_id in text.
    :param text: The text to process
    :param old_id: The old sample ID to replace
    :param new_id: The new sample ID to replace with
    :return: The new text and the number of replacements
    """
    # A function replacement keeps backslashes in new_id literal
    return id_pattern(old_id).subn(lambda _m: new_id, text)


def count_glued(value, old_id, n_replaced):
    """
    Count occurrences of old_id in value that were not replaced because they
    are glued to other letters or digits (e.g. "sample1L1").
    :param value: The original value
    :param old_id: The old sample ID
    :param n_replaced: Number of whole-token occurrences that were replaced
    """
    return len(re.findall(re.escape(old_id), value)) - n_replaced


def process_pg_line(line, old_id, new_id):
    """
    Process a @PG line, replacing old_id with new_id in the command field,
    simplifying file paths to just the base name.
    :param line: The @PG line to process
    :param old_id: The old sample ID to replace
    :param new_id: The new sample ID to replace with
    """
    line = re.sub(r"([^\s:]+/[^\s]+)", lambda m: os.path.basename(m.group(0)), line)
    return replace_id(line, old_id, new_id)


def process_rg_line(rg_line, old_id, new_id) -> tuple[str, str, str]:
    """
    Process a @RG line, replacing old_id with new_id in every field value
    (ID, SM, LB, DS, ...), so that no trace of the old ID is left.
    The SM field must contain the old ID (renamed) or already the new ID.
    :param rg_line: The @RG line to process
    :param old_id: The old sample ID to replace
    :param new_id: The new sample ID to replace with
    :return: The new @RG line, the original read group ID and the new one
    """
    fields = rg_line.rstrip("\n").split("\t")
    new_fields = [fields[0]]
    values = {}
    glued_tags = []
    for field in fields[1:]:
        tag, _, value = field.partition(":")
        new_value, n_replaced = replace_id(value, old_id, new_id)
        if count_glued(value, old_id, n_replaced) > 0:
            glued_tags.append(tag)
        values[tag] = (value, new_value)
        new_fields.append(f"{tag}:{new_value}")
    new_line = "\t".join(new_fields)

    if "ID" not in values:
        raise InvalidDataError(f"@RG line has no ID field: {rg_line}")
    rgid, new_rgid = values["ID"]

    sm = values.get("SM", (None, None))[0]
    if sm is None or not (id_pattern(old_id).search(sm) or id_pattern(new_id).search(sm)):
        raise InvalidDataError(
            f"Read group {rgid}: SM:{sm} does not match the old sample ID {old_id} "
            f"or the new sample ID {new_id}"
        )
    if glued_tags:
        print(
            f"WARNING: read group {rgid}: old sample ID '{old_id}' left unchanged in "
            f"{', '.join(glued_tags)} because it is attached to other letters or digits",
            file=sys.stderr,
        )
    return new_line, rgid, new_rgid


def process_header(header, old_id, new_id, out, rg_out=None) -> None:
    """
    Process the SAM/BAM header to replace old_id with new_id and write the output.
    Every @RG line is renamed and kept in place. Read group IDs that change are
    written to rg_out (old ID <tab> new ID, one per line) so the RG:Z tag of
    each read can be renamed to match.
    :param header: The SAM/BAM header lines to process.
    :param old_id: The old sample ID to replace
    :param new_id: The new sample ID to replace with
    :param out: Path to the output file
    :param rg_out: Path to the output file for the read group ID map
    """
    new_header = []
    rgid_map = {}
    new_rgids = {}  # new read group ID -> original read group ID
    for line in header:
        if line.startswith("@PG"):
            line, _ = process_pg_line(line, old_id, new_id)
        elif line.startswith("@RG"):
            line, rgid, new_rgid = process_rg_line(line, old_id, new_id)
            if new_rgid in new_rgids:
                raise InvalidDataError(
                    f"Read groups {new_rgids[new_rgid]} and {rgid} would both be named {new_rgid} after renaming"
                )
            new_rgids[new_rgid] = rgid
            if new_rgid != rgid:
                rgid_map[rgid] = new_rgid
        new_header.append(line)

    if rg_out and rgid_map:
        with open(rg_out, "wt") as rgfile:
            for rgid, new_rgid in rgid_map.items():
                rgfile.write(f"{rgid}\t{new_rgid}\n")
    with open(out, "wt") as outfile:
        outfile.write("\n".join(new_header) + "\n")


def main():
    """
    Main function to parse arguments and process BAM header
    """
    # Parse command line arguments
    parser = argparse.ArgumentParser(add_help=True)
    parser.add_argument(
        "-v", "--version", action="version", version="%(prog)s " + VERSION
    )
    parser.add_argument("path", type=str, help="BAM path")
    parser.add_argument("--new_id", type=str, required=True, help="New sample ID")
    parser.add_argument(
        "--old_id", type=str, required=True, help="Sample ID to be replaced"
    )
    parser.add_argument(
        "--output", "-o", type=str, default="new.header.sam", help="Output path"
    )
    parser.add_argument(
        "--rg_output",
        type=str,
        default="rg_map.tsv",
        help="Output file for the read group IDs to rename in reads (old <tab> new)",
    )
    args = parser.parse_args()

    # Verify EOF
    pysam.samtools.quickcheck(args.path)

    # Get header
    header = pysam.samtools.view("-H","--no-PG", args.path, catch_stdout=True).splitlines()

    # Process header and output the read group ID map if needed
    process_header(header, args.old_id, args.new_id, args.output, args.rg_output)


if __name__ == "__main__":
    main()
