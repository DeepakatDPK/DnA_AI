#!/usr/bin/env python3
import argparse
import json
import os
import sys
from datetime import datetime, timezone
from typing import Any, Dict, List, Optional


def ts_now() -> str:
    return datetime.now(timezone.utc).replace(microsecond=0).isoformat()


def emit(payload: Dict[str, Any], exit_code: int = 0) -> None:
    print(json.dumps(payload, ensure_ascii=True))
    raise SystemExit(exit_code)


def normalize_row(row: Any) -> Dict[str, Any]:
    if row is None:
        return {}
    if hasattr(row, "_asdict"):
        return dict(row._asdict())
    if isinstance(row, dict):
        return row
    return {"value": str(row)}


def parse_login(login: str) -> Optional[int]:
    if not login:
        return None
    try:
        return int(login)
    except ValueError:
        return None


def mt5_import():
    try:
        import MetaTrader5 as mt5  # type: ignore

        return mt5, None
    except Exception as exc:  # pragma: no cover
        return None, str(exc)


def build_init_kwargs(args: argparse.Namespace) -> Dict[str, Any]:
    kwargs: Dict[str, Any] = {}
    if args.terminal_path:
        kwargs["path"] = args.terminal_path
    login = parse_login(args.login)
    if login is not None:
        kwargs["login"] = login
    if args.server:
        kwargs["server"] = args.server
    if args.password_env:
        pwd = os.environ.get(args.password_env, "")
        if pwd:
            kwargs["password"] = pwd
    return kwargs


def ensure_symbol(mt5: Any, symbol: str) -> bool:
    info = mt5.symbol_info(symbol)
    if info is None:
        return False
    if not info.visible:
        return bool(mt5.symbol_select(symbol, True))
    return True


def collect_positions(mt5: Any, symbol: str) -> List[Dict[str, Any]]:
    if symbol:
        rows = mt5.positions_get(symbol=symbol)
    else:
        rows = mt5.positions_get()
    if rows is None:
        return []
    return [normalize_row(r) for r in rows]


def action_health(mt5: Any) -> Dict[str, Any]:
    terminal = normalize_row(mt5.terminal_info())
    account = normalize_row(mt5.account_info())
    return {
        "ok": True,
        "timestamp": ts_now(),
        "terminal": terminal,
        "account": account,
    }


def action_tick(mt5: Any, symbol: str) -> Dict[str, Any]:
    if not ensure_symbol(mt5, symbol):
        return {"ok": False, "error": f"Symbol unavailable: {symbol}", "timestamp": ts_now()}
    tick = mt5.symbol_info_tick(symbol)
    if tick is None:
        return {"ok": False, "error": f"No tick for symbol: {symbol}", "timestamp": ts_now()}
    row = normalize_row(tick)
    return {
        "ok": True,
        "timestamp": ts_now(),
        "tick": {
            "symbol": symbol,
            "bid": row.get("bid"),
            "ask": row.get("ask"),
            "time": row.get("time"),
            "time_msc": row.get("time_msc"),
            "spread": row.get("spread"),
        },
    }


def action_order(mt5: Any, args: argparse.Namespace) -> Dict[str, Any]:
    if args.side not in ("buy", "sell"):
        return {"ok": False, "error": "order action requires --side buy|sell", "timestamp": ts_now()}
    if args.volume <= 0:
        return {"ok": False, "error": "order action requires --volume > 0", "timestamp": ts_now()}
    if args.allow_live != "1" and args.mode == "live":
        return {"ok": False, "error": "Live order blocked. Pass allow_live=1 only after manual authorization.", "timestamp": ts_now()}
    if not ensure_symbol(mt5, args.symbol):
        return {"ok": False, "error": f"Symbol unavailable: {args.symbol}", "timestamp": ts_now()}

    tick = mt5.symbol_info_tick(args.symbol)
    if tick is None:
        return {"ok": False, "error": f"No tick for symbol: {args.symbol}", "timestamp": ts_now()}

    tick_row = normalize_row(tick)
    order_type = mt5.ORDER_TYPE_BUY if args.side == "buy" else mt5.ORDER_TYPE_SELL
    price = float(tick_row.get("ask") if args.side == "buy" else tick_row.get("bid"))

    request: Dict[str, Any] = {
        "action": mt5.TRADE_ACTION_DEAL,
        "symbol": args.symbol,
        "volume": float(args.volume),
        "type": order_type,
        "price": price,
        "deviation": int(args.deviation),
        "magic": int(args.magic),
        "comment": args.comment,
        "type_time": mt5.ORDER_TIME_GTC,
        "type_filling": mt5.ORDER_FILLING_IOC,
    }
    if args.stop_loss > 0:
        request["sl"] = float(args.stop_loss)
    if args.take_profit > 0:
        request["tp"] = float(args.take_profit)

    result = mt5.order_send(request)
    if result is None:
        return {"ok": False, "error": "order_send returned None", "timestamp": ts_now(), "last_error": mt5.last_error()}

    row = normalize_row(result)
    ok = int(row.get("retcode", 0)) == int(mt5.TRADE_RETCODE_DONE)
    return {
        "ok": ok,
        "timestamp": ts_now(),
        "status": "filled-bridge" if ok else "rejected-bridge",
        "order_id": str(row.get("order", "")),
        "retcode": row.get("retcode"),
        "comment": row.get("comment"),
        "request": request,
        "result": row,
    }


def action_snapshot(mt5: Any, symbol: str) -> Dict[str, Any]:
    account = normalize_row(mt5.account_info())
    tick_payload = action_tick(mt5, symbol)
    positions = collect_positions(mt5, symbol)

    floating = 0.0
    for pos in positions:
        try:
            floating += float(pos.get("profit", 0.0))
        except Exception:
            continue

    balance = float(account.get("balance", 0.0) or 0.0)
    equity = float(account.get("equity", 0.0) or 0.0)
    margin = float(account.get("margin", 0.0) or 0.0)
    free_margin = float(account.get("margin_free", 0.0) or 0.0)

    return {
        "ok": True,
        "timestamp": ts_now(),
        "symbol": symbol,
        "account": {
            "login": account.get("login"),
            "server": account.get("server"),
            "currency": account.get("currency"),
            "balance": balance,
            "equity": equity,
            "margin": margin,
            "free_margin": free_margin,
        },
        "tick": tick_payload.get("tick") if tick_payload.get("ok") else {},
        "positions": positions,
        "pnl": {
            "floating_unrealized": round(floating, 6),
            "equity_minus_balance": round(equity - balance, 6),
            "open_positions": len(positions),
        },
    }


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="DnA AI MT5 Python bridge")
    parser.add_argument("--action", required=True, choices=["health", "tick", "order", "snapshot"])
    parser.add_argument("--mode", default="demo", choices=["sim", "demo", "live"])
    parser.add_argument("--symbol", default="XAUUSD")
    parser.add_argument("--side", default="")
    parser.add_argument("--volume", type=float, default=0.01)
    parser.add_argument("--entry_price", type=float, default=0.0)
    parser.add_argument("--stop_loss", type=float, default=0.0)
    parser.add_argument("--take_profit", type=float, default=0.0)
    parser.add_argument("--allow_live", default="0")
    parser.add_argument("--deviation", type=int, default=20)
    parser.add_argument("--magic", type=int, default=404404)
    parser.add_argument("--comment", default="DnA AI")
    parser.add_argument("--terminal_path", default="")
    parser.add_argument("--login", default="")
    parser.add_argument("--server", default="")
    parser.add_argument("--password_env", default="DNA_MT5_AUTH")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    mt5, import_error = mt5_import()
    if mt5 is None:
        emit(
            {
                "ok": False,
                "error": (
                    "MetaTrader5 package import failed. Install with "
                    "pip install -r trading/mt5/requirements.txt"
                ),
                "detail": import_error,
                "timestamp": ts_now(),
            },
            0,
        )

    init_kwargs = build_init_kwargs(args)
    initialized = mt5.initialize(**init_kwargs) if init_kwargs else mt5.initialize()
    if not initialized:
        emit(
            {
                "ok": False,
                "error": "mt5.initialize() failed",
                "last_error": mt5.last_error(),
                "timestamp": ts_now(),
            },
            0,
        )

    try:
        if args.action == "health":
            emit(action_health(mt5), 0)
        if args.action == "tick":
            emit(action_tick(mt5, args.symbol), 0)
        if args.action == "order":
            emit(action_order(mt5, args), 0)
        if args.action == "snapshot":
            emit(action_snapshot(mt5, args.symbol), 0)

        emit({"ok": False, "error": f"Unsupported action: {args.action}", "timestamp": ts_now()}, 1)
    finally:
        try:
            mt5.shutdown()
        except Exception:
            pass


if __name__ == "__main__":
    main()

