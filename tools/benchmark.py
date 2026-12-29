#!/usr/bin/env python3
"""Measure the exact exported Linux GLAZIER player. Standard-library only."""
from __future__ import annotations

import argparse
import hashlib
import json
import math
import os
from pathlib import Path
import subprocess
import sys
import time

PHASES = ["normal_play", "greenhouse", "boss_gardener", "boss_last_form",
          "destruction_burst", "transitions", "reloads"]


def sha256(path: Path) -> str:
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def nearest_rank(values: list[float], percentile: float) -> float:
    return sorted(values)[math.ceil(len(values) * percentile) - 1]


def verify(report: dict, allow_dummy: bool = False) -> None:
    if report["schema"] != 1 or not report["complete"] or report["error"]:
        raise ValueError(f"incomplete benchmark: {report.get('error', '')}")
    meta = report["metadata"]
    if not meta["save_isolation"]:
        raise ValueError("save isolation was not verified")
    valid_render = bool(meta["render_measurements_valid"])
    if not valid_render and not allow_dummy:
        raise ValueError("no actual graphics renderer; this is a CPU-only smoke test")
    expected = PHASES + (["long_streaming"] if meta["long"] else [])
    if [p["name"] for p in report["phases"]] != expected:
        raise ValueError("wrong or missing benchmark phases")
    for p in report["phases"]:
        xs = p["raw_frame_ms"]
        d = p["frame_ms"]
        if len(xs) < (48 if meta["quick"] else 240) or d["count"] != len(xs):
            raise ValueError(f"{p['name']}: too few or inconsistent samples")
        if not all(math.isfinite(x) and x >= 0.0 for x in xs):
            raise ValueError(f"{p['name']}: impossible measured frame interval")
        for key, pct in [("p50", .5), ("p95", .95), ("p99", .99)]:
            if not math.isclose(d[key], nearest_rank(xs,pct), rel_tol=1e-10):
                raise ValueError(f"{p['name']}: invalid {key}")
        fraction = sum(x > 1000/60 for x in xs) / len(xs)
        if not math.isclose(fraction, p["fraction_over_16_67"], rel_tol=1e-9):
            raise ValueError(f"{p['name']}: invalid miss count")
        if valid_render and p["drawn_frames"] <= 0:
            raise ValueError(f"{p['name']}: no drawn frames")
        if p["name"] == "destruction_burst" and p["observed_max_decorative_chips"] < 6:
            raise ValueError("the destruction fixture did not exercise the particle pipeline")
        minimum = {"transitions":4 if meta["quick"] else 12,
                   "reloads":3 if meta["quick"] else 8,"long_streaming":100}.get(p["name"],0)
        if p["completed_transition_or_reload_ops"] < minimum:
            raise ValueError(f"{p['name']}: operation count too small")
        if meta["os"] == "Linux" and p["rss_kib"]["peak_sampled"] <= 0:
            raise ValueError(f"{p['name']}: no process RSS observation")


def table(report: dict) -> str:
    meta = report["metadata"]
    lines = [
        f"GLAZIER — {'quick' if meta['quick'] else 'standard'} benchmark",
        f"Engine: {meta['godot']['string']}, release={meta['feature_release']}",
        f"CPU: {meta['cpu']} | GPU: {meta['adapter'] or 'not available'}",
        f"Renderer: {meta['renderer']}/{meta['rendering_driver']} | display={meta['display_server']}",
        f"GPU/draw measurements valid: {meta['render_measurements_valid']}",
        f"Requested {meta['requested_resolution']}, actual {meta['resolution_final']['viewport_texture']}, "
        f"3D {meta['resolution_final']['nominal_internal_3d']}, quality={meta['quality']}",
        f"Mode: max_fps={meta['effective_engine_max_fps']} | {meta['vsync']} | audio={meta.get('audio_driver', 'unreported')}",
        "",
        f"{'phase':<22} {'n':>5} {'p50 ms':>8} {'p95 ms':>8} {'p99 ms':>8} {'>16.67%':>8} {'draw p95':>9} {'RSS MiB':>9} {'ops':>4}",
    ]
    for p in report["phases"]:
        d = p["frame_ms"]
        lines.append(f"{p['name']:<22} {d['count']:5d} {d['p50']:8.2f} {d['p95']:8.2f} {d['p99']:8.2f} "
                     f"{p['fraction_over_16_67']*100:8.1f} {p['draw_calls']['p95']:9.0f} "
                     f"{p['rss_kib']['peak_sampled']/1024:9.1f} {p['completed_transition_or_reload_ops']:4d}")
    lines.append("")
    if "engine_start_to_first_processed_view_ms" in meta:
        lines.append(f"Engine boot to first processed fixture: {meta['engine_start_to_first_processed_view_ms']} ms.")
    if "process_cpu_core_equivalents" in report["phases"][0]:
        core_text=", ".join(f"{p['name']} {p['process_cpu_core_equivalents']:.2f}"
                            for p in report["phases"] if p['process_cpu_core_equivalents']>=0)
        if core_text:lines.append("Average CPU core-equivalents (process only): "+core_text)
    for p in report["phases"]:
        if p["completed_transition_or_reload_ops"]:
            op = p["operation_ms"]
            lines.append(f"{p['name']} synchronous entry/reload p50/p95/p99: "
                         f"{op['p50']:.2f}/{op['p95']:.2f}/{op['p99']:.2f} ms; "
                         f"RSS start/end {p['rss_kib']['start']/1024:.1f}/{p['rss_kib']['end']/1024:.1f} MiB; "
                         f"nodes start/end {p['nodes']['start']}/{p['nodes']['end']}.")
    lines.extend(["","Wall-clock frame intervals include scheduling and rendering submission; "
                   "not isolated GPU fence timings. Do not equate another device to Vega 7.",
                  "Performance fixtures bypass narrative progression in a unique benchmark-only save; "
                  "destruction stress adds explicit decorative events through the real view pipeline."])
    actual = meta["resolution_final"]["viewport_texture"]
    desired = meta["requested_resolution"]
    if actual != desired:
        lines.append("WARNING: actual viewport differs from request (e.g. compositor constraint).")
    if meta["resolution_final"]["nominal_internal_3d"] != actual:
        lines.append("NOTE: internal 3D is scaled; not native rendering at the output resolution.")
    return "\n".join(lines)+"\n"


def main() -> int:
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--binary",type=Path,help="exported executable, not the Godot editor")
    cli.add_argument("--out",type=Path,default=Path("benchmark-results"))
    cli.add_argument("--quick",action="store_true")
    cli.add_argument("--long",action="store_true")
    cli.add_argument("--size",default="1920x1080")
    cli.add_argument("--quality",choices=[0,1,2],type=int,default=1)
    cli.add_argument("--cap",choices=[0,60],type=int,action="append",help="default both 0 then 60")
    cli.add_argument("--display-driver",choices=["wayland","x11","headless"])
    cli.add_argument("--audio-driver",help="e.g. Dummy for cloud (recorded in driver metadata)")
    cli.add_argument("--allow-dummy",action="store_true",help="allow CPU-only smoke; no graphics evidence")
    cli.add_argument("--validate-existing",type=Path,help="verify and summarize a previously emitted JSON")
    args=cli.parse_args()
    if args.validate_existing:
        report=json.loads(args.validate_existing.read_text())
        verify(report,args.allow_dummy)
        print(table(report),end="")
        return 0
    if not args.binary:
        cli.error("--binary or --validate-existing is required")
    binary=args.binary.resolve()
    if not binary.is_file() or not os.access(binary,os.X_OK):
        cli.error("exported executable missing or not executable")
    out=args.out.resolve()
    out.mkdir(parents=True,exist_ok=True)
    identity={"binary":binary.name,"binary_sha256":sha256(binary)}
    profile=out / f"isolated-profile-{os.getpid()}-{time.time_ns()}"
    profile.mkdir()
    env=os.environ.copy()
    for var,folder in [("XDG_DATA_HOME","data"),("XDG_CACHE_HOME","cache"),("XDG_CONFIG_HOME","config")]:
        directory=profile/folder
        directory.mkdir()
        env[var]=str(directory)
    options=[]
    if args.display_driver: options+=["--display-driver",args.display_driver]
    if args.audio_driver: options+=["--audio-driver",args.audio_driver]
    for cap in args.cap or [0,60]:
        report_file=out/f"cap-{cap}.json"
        logfile=out/f"cap-{cap}.log"
        command=[str(binary),*options,"--","--benchmark",f"--bench-cap={cap}",
                 f"--bench-size={args.size}",f"--bench-quality={args.quality}",f"--bench-report={report_file}"]
        if args.quick:command.append("--bench-quick")
        if args.long:command.append("--bench-long")
        with logfile.open("w") as f:
            p=subprocess.Popen(command,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,bufsize=1)
            assert p.stdout is not None
            for line in p.stdout:
                f.write(line)
                f.flush()
                if line.startswith("BENCH ") or "ERROR" in line:print(line,end="",flush=True)
            status=p.wait()
        if status != 0:
            raise ValueError(f"benchmark process exited {status}; see {logfile}")
        report=json.loads(report_file.read_text())
        verify(report,args.allow_dummy)
        report["binary_evidence"]={**identity,"exit":status,
                                   "cli":command[1:],"audio_driver_requested":args.audio_driver}
        report_file.write_text(json.dumps(report,indent=2,ensure_ascii=False)+"\n")
        text=table(report)
        (out/f"cap-{cap}.txt").write_text(text)
        print(text,end="")
    return 0


if __name__=="__main__":
    try:sys.exit(main())
    except (OSError,ValueError,KeyError,TypeError) as error:
        print(f"benchmark: {error}",file=sys.stderr)
        sys.exit(2)
