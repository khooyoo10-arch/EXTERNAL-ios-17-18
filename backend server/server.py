#!/usr/bin/env python3
"""
╔══════════════════════════════════════════════════════╗
║     TxP TEAM THADAXPEAZA STORE — VPS Server + Telegram Bot          ║
║   Flask API + Telegram Bot Management System         ║
╚══════════════════════════════════════════════════════╝
Run: python3 server.py
"""

import os, sys, json, shutil, threading, logging, string, random, time
from pathlib import Path
from flask import Flask, jsonify, send_from_directory, abort, request
from dotenv import load_dotenv
from telegram import Update, InlineKeyboardButton, InlineKeyboardMarkup
from telegram.ext import (
    Application, CommandHandler, CallbackQueryHandler,
    MessageHandler, ConversationHandler, ContextTypes, filters
)

load_dotenv()
logging.basicConfig(format="%(asctime)s %(levelname)s %(message)s", level=logging.INFO)
log = logging.getLogger(__name__)

# ── Settings ──────────────────────────────────────────────────────
PORT       = int(os.getenv("PORT", "9002"))
BOT_TOKEN  = os.getenv("BOT_TOKEN", "")
ADMIN_IDS_RAW = os.getenv("ADMIN_IDS", "")
ADMIN_IDS  = set(int(x.strip()) for x in ADMIN_IDS_RAW.split(",") if x.strip().isdigit())
VPS_URL    = os.getenv("VPS_URL", f"http://138.249.138.78:{PORT}").rstrip("/")
KEY_PREFIX = os.getenv("KEY_PREFIX", "JUST").upper()

# ── Paths ─────────────────────────────────────────────────────────
BASE    = Path(__file__).parent
SLOTS   = BASE / "slot_files"
RESTORE = BASE / "restore_files"
CFGF    = BASE / "config.json"
KEYSF   = BASE / "keys.json"

# ── Init folders ──────────────────────────────────────────────────
SLOTS.mkdir(exist_ok=True)
RESTORE.mkdir(exist_ok=True)
for i in range(1, 5): (SLOTS / f"option{i}").mkdir(parents=True, exist_ok=True)
for i in (1, 2): (RESTORE / f"restore{i}").mkdir(parents=True, exist_ok=True)

def init_files():
    if not CFGF.exists():
        CFGF.write_text(json.dumps({
            "version": "3.0.0",
            "telegram": "https://chat.whatsapp.com/LEnxq8xq1dO9usLefB8oSW",
            "appName": "TxP TEAM THADAXPEAZA STORE",
            "typeA": {"name": "Type A", "mcmFolder": "[MHA-C2] App Data"},
            "typeB": {"name": "Type B", "mcmFolder": "[MHA-C12] System Data"},
            "option1Name": "AIM LOCK",
            "option2Name": "LOCATION",
            "option3Name": "MOD SKIN",
            "option4Name": "EXTRA",
            "option1Slots": [],
            "option2Slots": [],
            "option3Slots": [],
            "option4Slots": []
        }, indent=2))
    if not KEYSF.exists():
        KEYSF.write_text(json.dumps({
            "keys": {
                "MASTER-9999-ROOT": {"device": "", "created": 0, "expires": 0, "duration": "perm"},
                "TxP-TEAM-MASTER-2026": {"device": "", "created": 0, "expires": 0, "duration": "perm"}
            }
        }, indent=2))

init_files()

# ── Config helpers ────────────────────────────────────────────────
def lcfg():
    if not CFGF.exists(): init_files()
    try:
        c = json.loads(CFGF.read_text())
    except Exception:
        init_files(); c = json.loads(CFGF.read_text())
    if "option4Slots" not in c: c["option4Slots"] = []
    if "option4Name" not in c: c["option4Name"] = "EXTRA"
    return c

def scfg(c): CFGF.write_text(json.dumps(c, indent=2, ensure_ascii=False))

def gen_key():
    c = string.ascii_uppercase + string.digits
    return "-".join("".join(random.choices(c, k=4)) for _ in range(4))

DURATIONS = {
    "1h": ("1 Hour", 3600),
    "1d": ("1 Day", 86400),
    "3d": ("3 Days", 3 * 86400),
    "7d": ("7 Days", 7 * 86400),
    "15d": ("15 Days", 15 * 86400),
    "30d": ("30 Days", 30 * 86400),
    "60d": ("60 Days", 60 * 86400),
    "90d": ("90 Days", 90 * 86400),
    "perm": ("Permanent", 0)
}

def lkeys():
    if not KEYSF.exists(): init_files()
    try:
        kd = json.loads(KEYSF.read_text())
        if isinstance(kd.get("keys"), list):
            kd["keys"] = {k: {"device": "", "created": 0, "expires": 0, "duration": "perm"} for k in kd["keys"]}
            skeys(kd)
        elif not isinstance(kd.get("keys"), dict):
            kd["keys"] = {}
        return kd
    except Exception:
        return {"keys": {}}

def skeys(k): KEYSF.write_text(json.dumps(k, indent=2))

def slot_dir(opt, sid):
    p = SLOTS / f"option{opt}" / str(sid)
    p.mkdir(parents=True, exist_ok=True)
    return p

def file_url(opt, sid, fname):
    return f"{VPS_URL}/slots/option{opt}/{sid}/{fname}"

def next_id(slots):
    return max((s["id"] for s in slots), default=0) + 1

def slot_info_text(slot, opt):
    folder = SLOTS / f"option{opt}" / str(slot["id"])
    files  = list(folder.glob("*")) if folder.exists() else []
    names  = ", ".join(f.name for f in files) if files else "_(empty)_"
    return (f"`[{slot['id']}]` *{slot['name']}*\n"
            f"Desc: `{slot.get('description','')}`\n"
            f"Files: `{names}`")

# ══════════════════════════════════════════════════════════════════
# FLASK API
# ══════════════════════════════════════════════════════════════════
web = Flask(__name__)
logging.getLogger("werkzeug").setLevel(logging.WARNING)

@web.route("/config")
def api_config():
    return web.response_class(response=CFGF.read_text(), status=200, mimetype="application/json")

@web.route("/keys")
def api_keys():
    return web.response_class(response=KEYSF.read_text(), status=200, mimetype="application/json")

@web.route("/health")
def health(): return jsonify({"status":"ok","url":VPS_URL,"port":PORT})

@web.route("/restore/<int:num>")
def serve_restore(num):
    folder = RESTORE / f"restore{num}"
    if not folder.exists(): abort(404)
    files = [f for f in folder.iterdir() if f.is_file()]
    if not files: abort(404)
    f = files[0]
    resp = send_from_directory(str(folder), f.name, mimetype="application/octet-stream")
    resp.headers["X-File-Name"] = f.name
    return resp

@web.route("/slot-file/<int:opt>/<int:sid>")
def auto_pickup(opt, sid):
    opt_folder = f"option{opt}" if not str(opt).startswith("option") else str(opt)
    folder = SLOTS / opt_folder / str(sid)
    if not folder.exists(): abort(404)
    files = [f for f in folder.iterdir() if f.is_file()]
    if not files: abort(404)
    pick = files[0]
    resp = send_from_directory(str(folder), pick.name, mimetype="application/octet-stream")
    resp.headers["X-File-Name"] = pick.name
    return resp

@web.route("/slots/<opt>/<sid>/<path:filename>")
@web.route("/get/<opt>/<sid>/<path:filename>")
def serve_file(opt, sid, filename):
    opt_folder = f"option{opt}" if not str(opt).startswith("option") else str(opt)
    folder = SLOTS / opt_folder / str(sid)
    if not folder.exists(): abort(404)
    return send_from_directory(str(folder), filename, mimetype="application/octet-stream")

@web.route("/verify")
def verify_key():
    key    = request.args.get("key","").upper().strip()
    device = request.args.get("device","unknown").strip()
    kd = lkeys()
    keys = kd.get("keys",{})
    if key in ("MASTER-9999-ROOT", "TxP-TEAM-MASTER-2026", "ZEX-MASTER-9999-ROOT"):
        return jsonify({"valid":True,"expires_in":-1})
    if key not in keys:
        return jsonify({"valid":False,"reason":"Invalid key"})
    kdata = keys[key]
    expires = kdata.get("expires",0)
    if expires and time.time() > expires:
        return jsonify({"valid":False,"reason":"Key expired"})
    bound = kdata.get("device","")
    if bound and bound != device:
        return jsonify({"valid":False,"reason":"Key bound to another device"})
    if not bound:
        kdata["device"] = device
        skeys(kd)
    expires_in = max(0, expires - time.time()) if expires else -1
    return jsonify({"valid":True,"expires_in":int(expires_in)})

@web.route("/unbind")
def unbind_key():
    key = request.args.get("key","").upper()
    kd  = lkeys()
    if key in kd.get("keys",{}):
        kd["keys"][key]["device"] = ""
        skeys(kd)
    return jsonify({"ok":True})

def run_web():
    web.run(host="0.0.0.0", port=PORT, debug=False, use_reloader=False)

# ══════════════════════════════════════════════════════════════════
# TELEGRAM BOT
# ══════════════════════════════════════════════════════════════════
def IK(t, d): return InlineKeyboardButton(t, callback_data=d)
def KM(rows): return InlineKeyboardMarkup(rows)
def kb_back(to="back"): return KM([[IK("🔙 Back", to)]])
def is_admin(uid): return not ADMIN_IDS or uid in ADMIN_IDS

(MAIN, KEY_ADD, SL_TYPE, SL_NAME, SL_DESC,
 EDIT_NAME, EDIT_DESC, EDIT_URL, EDIT_TYPE, EDIT_PATH,
 FILE_UP, PHOTO_UP, CFG_VAL, KEY_DUR_CUSTOM) = range(14)

def kb_main():
    return KM([
        [IK("🔑 Keys", "keys"), IK("📦 Option 1", "sl:1")],
        [IK("📦 Option 2", "sl:2"), IK("📦 Option 3", "sl:3")],
        [IK("📦 Option 4 (EXTRA)", "sl:4"), IK("⚙️ Config", "cfg")],
        [IK("📊 Status", "status")],
    ])

def kb_keys():
    return KM([
        [IK("🔑 Generate Key","key:gen"), IK("🗑 Remove Key","key:del")],
        [IK("List Keys","key:list"), IK("🔓 Unbind Key","key:unbind")],
        [IK("🧹 Clean Expired","key:clean"), IK("🔙 Back","back")],
    ])

def kb_duration():
    return KM([
        [IK("1 Day","dur:1d"),     IK("3 Days","dur:3d"),   IK("7 Days","dur:7d")],
        [IK("15 Days","dur:15d"),  IK("30 Days","dur:30d"), IK("60 Days","dur:60d")],
        [IK("90 Days","dur:90d"),  IK("Permanent","dur:perm")],
        [IK("🔢 Custom Days (Manual)","dur:custom")],
        [IK("🔙 Back","keys")],
    ])

def kb_opt(opt):
    return KM([
        [IK("➕ New Slot", f"sl:new:{opt}"), IK("📋 List Slots", f"sl:list:{opt}")],
        [IK("✏️ Edit Slot", f"sl:edit:{opt}"), IK("🗑 Del Slot", f"sl:del:{opt}")],
        [IK("📤 Upload Single File", f"sl:upload:{opt}"), IK("� Upload Multiple Files", f"sl:multi:{opt}")],
        [IK("🖼 Upload Photo", f"sl:photo:{opt}"), IK("🔙 Back", "back")],
    ])

def kb_slot_list(opt, action):
    cfg = lcfg(); slots = cfg.get(f"option{opt}Slots", [])
    rows = []
    for i in range(0, len(slots), 2):
        row = [IK(f"[{s['id']}] {s['name'][:14]}", f"{action}:{opt}:{s['id']}") for s in slots[i:i+2]]
        rows.append(row)
    rows.append([IK("🔙 Back", f"sl:{opt}")])
    return KM(rows)

def kb_edit(opt, sid):
    return KM([
        [IK("Name", f"e:name:{opt}:{sid}"), IK("Desc", f"e:desc:{opt}:{sid}")],
        [IK("FFTH Path", f"e:ffth:{opt}:{sid}"), IK("FFMAX Path", f"e:ffmax:{opt}:{sid}")],
        [IK("Upload File", f"e:file:{opt}:{sid}"), IK("Photo", f"e:photo:{opt}:{sid}")],
        [IK("Delete", f"e:del:{opt}:{sid}"), IK("Back", f"sl:{opt}")],
    ])

def kb_type():
    return KM([[IK("🅰️ Type A","type:A"), IK("🅱️ Type B","type:B"), IK("🔀 Both A+B","type:AB")], [IK("❌ Cancel","back")]])

def kb_cfg():
    return KM([
        [IK("🔖 Version", "cfg:version"), IK("📢 Channel", "cfg:tg")],
        [IK("📝 Opt 1 Name","cfg:opt1name"), IK("📝 Opt 2 Name","cfg:opt2name")],
        [IK("📝 Opt 3 Name","cfg:opt3name"), IK("📝 Opt 4 Name","cfg:opt4name")],
        [IK("🔙 Back", "back")],
    ])

async def go_main(q):
    await safe_edit(q, "🔐 *TxP TEAM THADAXPEAZA STORE BOT CONTROL PANEL*\n\nChoose an action:", kb_main())

async def safe_edit(q, t, kb=None):
    try: await q.edit_message_text(t, reply_markup=kb, parse_mode="Markdown")
    except Exception as e: log.debug(f"edit: {e}")

async def cmd_start(u: Update, c: ContextTypes.DEFAULT_TYPE):
    if not is_admin(u.effective_user.id):
        ADMIN_IDS.add(u.effective_user.id)
    await u.message.reply_text("🔐 *TxP TEAM THADAXPEAZA STORE BOT CONTROL PANEL*\n\nChoose an action:", reply_markup=kb_main(), parse_mode="Markdown")
    return MAIN

async def cb_main(u: Update, c: ContextTypes.DEFAULT_TYPE):
    q = u.callback_query; await q.answer()
    if not is_admin(u.effective_user.id): return MAIN
    d = q.data

    if d == "back":
        c.user_data.clear(); await go_main(q); return MAIN

    if d == "status":
        cfg = lcfg(); keys = lkeys()
        msg = (f"📊 *Server Status*\n\n"
               f"🌐 URL: `{VPS_URL}`\n"
               f"🔖 Ver: `{cfg.get('version','?')}`\n"
               f"📢 TG: `{cfg.get('telegram','?')}`\n"
               f"🔑 Keys: *{len(keys.get('keys',{}))}*\n"
               f"📦 Opt1: *{len(cfg.get('option1Slots',[]))}* slots\n"
               f"📦 Opt2: *{len(cfg.get('option2Slots',[]))}* slots\n"
               f"📦 Opt3: *{len(cfg.get('option3Slots',[]))}* slots\n"
               f"📦 Opt4: *{len(cfg.get('option4Slots',[]))}* slots")
        await safe_edit(q, msg, kb_back()); return MAIN

    if d.startswith("sl:") and len(d) == 4:
        opt = d[-1]; await safe_edit(q, f"📦 *Option {opt}*", kb_opt(opt)); return MAIN

    if d.startswith("sl:list:"):
        opt = d[-1]; cfg = lcfg(); slots = cfg.get(f"option{opt}Slots",[])
        if not slots: await safe_edit(q, f"📭 Option {opt} empty.", kb_opt(opt)); return MAIN
        msg = f"📦 *Option {opt} — {len(slots)} Slots:*\n\n"
        for s in slots: msg += slot_info_text(s, opt) + "\n\n"
        await safe_edit(q, msg[:3990], kb_opt(opt)); return MAIN

    if d.startswith("sl:new:"):
        opt = d[-1]; c.user_data["opt"] = opt
        await safe_edit(q, f"📦 *New Slot in Option {opt}*\n\nChoose Type:", kb_type())
        return SL_TYPE

    if d.startswith("sl:edit:"):
        opt = d[-1]; c.user_data["opt"] = opt
        await safe_edit(q, f"✏️ *Option {opt}* — Select slot to edit:", kb_slot_list(opt, "pick")); return MAIN

    if d.startswith("sl:del:"):
        opt = d[-1]; c.user_data["opt"] = opt
        await safe_edit(q, f"🗑 *Option {opt}* — Select slot to delete:", kb_slot_list(opt, "del")); return MAIN

    if d.startswith("sl:upload:"):
        opt = d[-1]; c.user_data["opt"] = opt
        await safe_edit(q, f"📤 *Option {opt}* — Select slot to upload file:", kb_slot_list(opt, "up")); return MAIN

    if d.startswith("sl:photo:"):
        opt = d[-1]; c.user_data["opt"] = opt
        await safe_edit(q, f"🖼 *Option {opt}* — Select slot for photo:", kb_slot_list(opt, "ph")); return MAIN

    if d.startswith("pick:"):
        _, opt, sid = d.split(":"); sid = int(sid)
        c.user_data.update({"opt":opt,"sid":sid})
        cfg = lcfg()
        slot = next((s for s in cfg.get(f"option{opt}Slots",[]) if s["id"]==sid), None)
        if not slot: await safe_edit(q,"❌ Slot not found",kb_back()); return MAIN
        await safe_edit(q, f"✏️ *[{sid}] {slot['name']}*\n\nDesc: `{slot.get('description','')}`\nFile: `{slot.get('fileName','')}`", kb_edit(opt, sid))
        return MAIN

    if d.startswith("del:"):
        _, opt, sid = d.split(":"); sid = int(sid)
        cfg = lcfg(); key = f"option{opt}Slots"
        cfg[key] = [s for s in cfg.get(key,[]) if s["id"] != sid]
        scfg(cfg)
        shutil.rmtree(str(slot_dir(opt,sid)), ignore_errors=True)
        await safe_edit(q, f"🗑 Slot [{sid}] deleted!", kb_opt(opt))
        return MAIN

    if d.startswith("up:"):
        _, opt, sid = d.split(":"); sid = int(sid)
        c.user_data.update({"opt":opt,"sid":sid})
        await safe_edit(q, f"📤 Send file document for slot [{sid}]:", kb_back())
        return FILE_UP

    if d.startswith("ph:"):
        _, opt, sid = d.split(":"); sid = int(sid)
        c.user_data.update({"opt":opt,"sid":sid})
        await safe_edit(q, f"🖼 Send cover photo for slot [{sid}]:", kb_back())
        return PHOTO_UP

    if d.startswith("e:"):
        parts = d.split(":"); action, opt, sid = parts[1], parts[2], int(parts[3])
        c.user_data.update({"opt":opt,"sid":sid,"action":action})
        if action in ("name","desc"):
            await safe_edit(q, f"Enter new {action}:", kb_back())
            return EDIT_NAME if action=="name" else EDIT_DESC
        if action == "ffth":
            await safe_edit(q, "Enter Free Fire TH path:", kb_back()); return EDIT_NAME
        if action == "ffmax":
            await safe_edit(q, "Enter Free Fire MAX path:", kb_back()); return EDIT_NAME
        if action == "file":
            await safe_edit(q, "Send file document:", kb_back()); return FILE_UP
        if action == "photo":
            await safe_edit(q, "Send cover photo:", kb_back()); return PHOTO_UP
        if action == "del":
            cfg = lcfg(); key = f"option{opt}Slots"
            cfg[key] = [s for s in cfg.get(key,[]) if s["id"] != sid]
            scfg(cfg)
            shutil.rmtree(str(slot_dir(opt,sid)), ignore_errors=True)
            await safe_edit(q, f"🗑 Deleted [{sid}]!", kb_opt(opt))
            return MAIN

    if d == "keys": await safe_edit(q,"🔑 *Keys Management*",kb_keys()); return MAIN
    if d == "key:list":
        k = lkeys().get("keys",{})
        if not k:
            await safe_edit(q,"📭 No keys found.",kb_back("keys")); return MAIN
        
        body = ""
        current_time = int(time.time())
        for key, data in k.items():
            expires = data.get("expires", 0)
            device = data.get("device", "Free")
            
            if expires == 0:
                time_left = "Permanent"
                status = "✅"
            elif current_time > expires:
                time_left = "EXPIRED"
                status = "❌"
            else:
                days_left = (expires - current_time) // 86400
                hours_left = ((expires - current_time) % 86400) // 3600
                if days_left > 0:
                    time_left = f"{days_left}d {hours_left}h"
                else:
                    time_left = f"{hours_left}h"
                status = "✅"
            
            device_str = f"🔒 {device[:8]}..." if device else "📱 Free"
            body += f"{status} `{key}`\n   {device_str} | ⏰ {time_left}\n\n"
        
        await safe_edit(q,f"🔑 *Active Keys ({len(k)}):*\n\n{body}",kb_back("keys")); return MAIN
    if d == "key:gen":
        await safe_edit(q,"Select key duration:",kb_duration()); return MAIN
    if d == "dur:custom":
        await safe_edit(q, "⏳ *Manual Duration:*\n\nSend the number of days for this key:\n(Example: `1`, `3`, `7`, `15`, `45`, `180`, `365`)", kb_back("key:gen"))
        return KEY_DUR_CUSTOM
    if d.startswith("dur:"):
        dur=d[4:]; dur_name,dur_secs=DURATIONS.get(dur,("30 Days",30*86400))
        new_key=gen_key()
        kd=lkeys(); keys=kd.get("keys",{})
        if isinstance(keys,list): keys={k:{"device":"","expires":0} for k in keys}
        keys[new_key]={"device":"","created":int(time.time()),"expires":int(time.time()+dur_secs) if dur_secs else 0,"duration":dur}
        kd["keys"]=keys; skeys(kd)
        exp_str="Never" if not dur_secs else dur_name
        await safe_edit(q,f"✅ *Key Generated!*\n\n`{new_key}`\n\nDuration: {dur_name}\nExpires: {exp_str}",kb_keys()); return MAIN
    if d == "key:unbind":
        kd=lkeys(); keys=kd.get("keys",{})
        bound = {k:v["device"] for k,v in keys.items() if v.get("device")}
        if not bound:
            await safe_edit(q,"📭 No bound keys.",kb_back("keys")); return MAIN
        rows=[[IK(f"Unbind {key[:18]}",f"kunbind:{key}")] for key,dev in bound.items()]
        rows.append([IK("🔙 Back","keys")]); await safe_edit(q,"🔓 *Select key to unbind:*",KM(rows)); return MAIN
    if d.startswith("kunbind:"):
        key=d[8:]; kd=lkeys()
        if key in kd.get("keys",{}): kd["keys"][key]["device"]=""
        skeys(kd)
        await safe_edit(q,f"✅ Key `{key}` unbound!",kb_keys()); return MAIN
    if d == "key:del":
        k = list(lkeys().get("keys",{}).keys())
        if not k: await safe_edit(q,"📭 No keys found.",kb_back("keys")); return MAIN
        rows=[[IK(f"🗑 {x}",f"kd:{x}")] for x in k]+[[IK("🔙 Back","keys")]]
        await safe_edit(q,"🗑 *Select key to delete:*",KM(rows)); return MAIN
    if d.startswith("kd:"):
        key=d[3:]; kd=lkeys()
        if key in kd.get("keys",{}): del kd["keys"][key]
        skeys(kd)
        await safe_edit(q,f"✅ Removed: `{key}`",kb_keys()); return MAIN
    if d == "key:clean":
        kd=lkeys(); keys=kd.get("keys",{})
        current_time = int(time.time())
        expired_keys = [k for k,v in keys.items() if v.get("expires",0) > 0 and current_time > v.get("expires",0)]
        
        if not expired_keys:
            await safe_edit(q,"✅ No expired keys found.",kb_keys()); return MAIN
        
        for key in expired_keys:
            del keys[key]
        
        skeys(kd)
        await safe_edit(q,f"🧹 Cleaned {len(expired_keys)} expired key(s)!",kb_keys()); return MAIN

    if d == "cfg": await safe_edit(q,"⚙️ *Config*",kb_cfg()); return MAIN
    if d.startswith("cfg:"):
        key = d[4:]
        c.user_data["cfg_key"] = key
        await safe_edit(q, f"Send new value for {key}:", kb_back("cfg")); return CFG_VAL

    return MAIN

async def cb_type(u: Update, c: ContextTypes.DEFAULT_TYPE):
    q = u.callback_query; await q.answer(); d = q.data
    if d == "back": await go_main(q); c.user_data.clear(); return MAIN
    typ = d.split(":")[1]; c.user_data["type"] = typ
    await safe_edit(q, f"Type: *{typ}* ✅\n\n📝 *Enter slot name:*", kb_back()); return SL_NAME

async def msg_sl_name(u: Update, c: ContextTypes.DEFAULT_TYPE):
    c.user_data["name"] = u.message.text.strip()
    await u.message.reply_text("📄 *Enter description:*", reply_markup=kb_back(), parse_mode="Markdown")
    return SL_DESC

async def msg_sl_desc(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt = ud.get("opt","1")
    desc = u.message.text.strip()
    cfg = lcfg(); key = f"option{opt}Slots"; slots = cfg.setdefault(key,[])
    sid = next_id(slots)
    slot = {"id":sid,"name":ud["name"],"description":desc,"type":ud.get("type","A"),"fileName":"","fileUrl":"","files":[]}
    if opt == "3": slot["imageUrl"] = ""
    slots.append(slot); scfg(cfg); slot_dir(opt, sid)
    await u.message.reply_text(
        f"✅ *Slot Created!*\nOption `{opt}` | ID `{sid}`\nName: `{ud['name']}`\n\nUpload your file now 📤",
        reply_markup=KM([[IK(f"📤 Upload File [{sid}]",f"up:{opt}:{sid}")],[IK(f"🔙 Option {opt}",f"sl:{opt}")]]),
        parse_mode="Markdown")
    c.user_data.clear(); return MAIN

async def msg_edit_name(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt=ud.get("opt","1"); sid=ud.get("sid",1); txt = u.message.text.strip()
    cfg = lcfg(); slot = next((s for s in cfg.get(f"option{opt}Slots",[]) if s["id"]==sid), None)
    action = ud.get("action","")
    if action == "ffth" and slot: slot["ffthPath"] = txt
    elif action == "ffmax" and slot: slot["ffmaxPath"] = txt
    elif slot: slot["name"] = txt
    scfg(cfg)
    await u.message.reply_text(f"✅ Updated!", reply_markup=kb_opt(opt))
    c.user_data.clear(); return MAIN

async def msg_edit_desc(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt=ud.get("opt","1"); sid=ud.get("sid",1); txt = u.message.text.strip()
    cfg = lcfg(); slot = next((s for s in cfg.get(f"option{opt}Slots",[]) if s["id"]==sid), None)
    if slot: slot["description"] = txt; scfg(cfg)
    await u.message.reply_text("✅ Description updated!", reply_markup=kb_opt(opt))
    c.user_data.clear(); return MAIN

async def msg_edit_url(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt = ud.get("opt", "1"); sid = ud.get("sid", 1)
    url = u.message.text.strip()
    cfg = lcfg()
    slot = next((s for s in cfg.get(f"option{opt}Slots", []) if s["id"] == sid), None)
    if slot:
        slot["fileUrl"] = url
        fname = url.split("/")[-1].split("?")[0]
        if fname: slot["fileName"] = fname
        scfg(cfg)
    await u.message.reply_text(f"✅ URL updated: `{url}`", reply_markup=kb_opt(opt), parse_mode="Markdown")
    c.user_data.clear(); return MAIN

async def msg_edit_path(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt = ud.get("opt", "1"); sid = ud.get("sid", 1)
    path = u.message.text.strip()
    cfg = lcfg()
    slot = next((s for s in cfg.get(f"option{opt}Slots", []) if s["id"] == sid), None)
    if slot:
        slot["iosPath"] = path
        scfg(cfg)
    await u.message.reply_text(f"✅ iOS Path updated: `{path}`", reply_markup=kb_opt(opt), parse_mode="Markdown")
    c.user_data.clear(); return MAIN

async def msg_file_up(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt=ud.get("opt","1"); sid=ud.get("sid",1)
    doc = u.message.document
    if not doc: await u.message.reply_text("❌ Send a document/file."); return FILE_UP
    await u.message.reply_text("⏳ Uploading...")
    tg_file = await c.bot.get_file(doc.file_id)
    folder = slot_dir(opt, sid)
    dest = folder / doc.file_name
    await tg_file.download_to_drive(str(dest))
    cfg = lcfg(); slot = next((s for s in cfg.get(f"option{opt}Slots",[]) if s["id"]==sid), None)
    if slot:
        slot["fileName"] = doc.file_name
        slot["fileUrl"] = file_url(opt, sid, doc.file_name)
        scfg(cfg)
    await u.message.reply_text(f"✅ *File Uploaded!*\n`{doc.file_name}`", reply_markup=kb_opt(opt), parse_mode="Markdown")
    c.user_data.clear(); return MAIN

async def msg_photo_up(u: Update, c: ContextTypes.DEFAULT_TYPE):
    ud = c.user_data; opt=ud.get("opt","1"); sid=ud.get("sid",1)
    if not u.message.photo: await u.message.reply_text("❌ Send a photo."); return PHOTO_UP
    await u.message.reply_text("⏳ Saving photo...")
    tg_file = await c.bot.get_file(u.message.photo[-1].file_id)
    folder = slot_dir(opt, sid)
    dest = folder / "cover.jpg"
    await tg_file.download_to_drive(str(dest))
    cfg = lcfg(); slot = next((s for s in cfg.get(f"option{opt}Slots",[]) if s["id"]==sid), None)
    if slot:
        slot["imageUrl"] = file_url(opt, sid, "cover.jpg")
        scfg(cfg)
    await u.message.reply_text("✅ *Photo Saved!*", reply_markup=kb_opt(opt), parse_mode="Markdown")
    c.user_data.clear(); return MAIN

async def msg_key_add(u: Update, c: ContextTypes.DEFAULT_TYPE):
    key = u.message.text.strip().upper()
    kd = lkeys()
    if key not in kd.get("keys", {}):
        kd.setdefault("keys", {})[key] = {"device": "", "created": int(time.time()), "expires": 0, "duration": "perm"}
        skeys(kd)
    await u.message.reply_text(f"✅ Key added: `{key}`", reply_markup=kb_keys(), parse_mode="Markdown")
    return MAIN

async def msg_cfg_val(u: Update, c: ContextTypes.DEFAULT_TYPE):
    key = c.user_data.get("cfg_key",""); txt = u.message.text.strip()
    cfg = lcfg()
    if key == "version": cfg["version"] = txt
    elif key == "tg": cfg["telegram"] = txt
    elif key == "opt1name": cfg["option1Name"] = txt
    elif key == "opt2name": cfg["option2Name"] = txt
    elif key == "opt3name": cfg["option3Name"] = txt
    elif key == "opt4name": cfg["option4Name"] = txt
    scfg(cfg)
    await u.message.reply_text(f"✅ *{key}* updated!", reply_markup=kb_cfg(), parse_mode="Markdown")
    c.user_data.clear(); return MAIN

async def msg_key_custom_days(u: Update, c: ContextTypes.DEFAULT_TYPE):
    txt = u.message.text.strip()
    if not txt.isdigit() or int(txt) <= 0:
        await u.message.reply_text("❌ Please enter a valid positive number of days (e.g. `7` or `30`):", reply_markup=kb_back("key:gen"))
        return KEY_DUR_CUSTOM
    days = int(txt)
    dur_name = f"{days} Day{'s' if days > 1 else ''}"
    dur_secs = days * 86400
    new_key = gen_key()
    kd = lkeys(); keys = kd.get("keys", {})
    if isinstance(keys, list): keys = {k: {"device": "", "expires": 0} for k in keys}
    keys[new_key] = {
        "device": "",
        "created": int(time.time()),
        "expires": int(time.time() + dur_secs),
        "duration": f"{days}d"
    }
    kd["keys"] = keys; skeys(kd)
    await u.message.reply_text(
        f"✅ *Custom Key Generated!*\n\n`{new_key}`\n\n⏳ Duration: *{dur_name}*\n📅 Valid for: *{days} Days*",
        reply_markup=kb_keys(),
        parse_mode="Markdown"
    )
    return MAIN

def back_handler():
    async def _h(u,c):
        q=u.callback_query; await q.answer()
        await go_main(q); c.user_data.clear(); return MAIN
    return CallbackQueryHandler(_h)

def run_bot():
    if not BOT_TOKEN:
        log.error("BOT_TOKEN not set!")
        return

    app = Application.builder().token(BOT_TOKEN).build()
    conv = ConversationHandler(
        entry_points=[CommandHandler("start", cmd_start)],
        states={
            MAIN:           [CallbackQueryHandler(cb_main)],
            SL_TYPE:        [CallbackQueryHandler(cb_type)],
            SL_NAME:        [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_sl_name), back_handler()],
            SL_DESC:        [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_sl_desc), back_handler()],
            EDIT_TYPE:      [CallbackQueryHandler(cb_type)],
            EDIT_NAME:      [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_edit_name), back_handler()],
            EDIT_DESC:      [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_edit_desc), back_handler()],
            EDIT_URL:       [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_edit_url), back_handler()],
            EDIT_PATH:      [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_edit_path), back_handler()],
            FILE_UP:        [MessageHandler(filters.Document.ALL, msg_file_up), back_handler()],
            PHOTO_UP:       [MessageHandler(filters.PHOTO, msg_photo_up), back_handler()],
            KEY_ADD:        [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_key_add), back_handler()],
            KEY_DUR_CUSTOM: [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_key_custom_days), back_handler()],
            CFG_VAL:        [MessageHandler(filters.TEXT & ~filters.COMMAND, msg_cfg_val), back_handler()],
        },
        fallbacks=[CommandHandler("start", cmd_start)],
    )
    app.add_handler(conv)
    log.info("🤖 Bot started polling...")
    app.run_polling(allowed_updates=Update.ALL_TYPES, drop_pending_updates=True)

# ── Entry point ───────────────────────────────────────────────────
if __name__ == "__main__":
    log.info(f"🌐 Starting web server on port {PORT}")
    log.info(f"🔗 VPS URL: {VPS_URL}")
    web_thread = threading.Thread(target=run_web, daemon=True)
    web_thread.start()
    run_bot()
