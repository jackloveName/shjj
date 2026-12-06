#!/usr/bin/env python3
import base64
import gzip
import json
import os
import subprocess
import time
import urllib.error
import urllib.parse
import urllib.request

BASE = "https://shjj.makcabxa02y.icu"
APP_BRAND = "拾花借记"
DATA_KEY_PREFIX = "SHJJ_USER_DATA_V1"
GZIP_PREFIX = "SHJJ_GZIP_V1:"


def request(method, path, body=None, token=None, timeout=20):
    url = path if path.startswith("http") else BASE + path
    data = None
    headers = {"Accept": "application/json"}
    if body is not None:
        data = json.dumps(body, ensure_ascii=False).encode("utf-8")
        headers["Content-Type"] = "application/json; charset=utf-8"
    if token:
        headers["Authorization"] = token
    req = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as response:
            return response.status, response.read()
    except urllib.error.HTTPError as error:
        return error.code, error.read()


def request_json(method, path, body=None, token=None, timeout=20):
    status, raw = request(method, path, body=body, token=token, timeout=timeout)
    try:
        value = json.loads(raw.decode("utf-8"))
    except Exception as error:
        raise RuntimeError(f"non-json response HTTP {status}: {error}")
    if status < 200 or status >= 300:
        raise RuntimeError(f"HTTP {status}: {value}")
    code = str(value.get("code", ""))
    if code not in ("", "200", "00000"):
        raise RuntimeError(f"business code {code}: {value.get('msg') or value.get('message')}")
    if code == "00000":
        return value.get("data")
    return value


def login(phone, password):
    key = b"-mall--password-"
    plain = str(int(time.time() * 1000)).encode() + password.encode()
    encrypted = subprocess.run(
        ["openssl", "enc", "-aes-128-ecb", "-K", key.hex(), "-nosalt"],
        input=plain,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        check=True,
    ).stdout
    body = {
        "sysType": 0,
        "socialType": 6,
        "tempUid": "",
        "userName": phone,
        "mobile": phone,
        "appBrand": APP_BRAND,
        "osName": "ios",
        "loginStatus": 2,
        "passWord": base64.b64encode(encrypted).decode(),
    }
    value = request_json("POST", "/mall_auth/ua/login", body=body)
    return read_token(value)


def read_token(value):
    current = value
    for _ in range(5):
        if isinstance(current, str):
            try:
                current = json.loads(current)
            except Exception:
                if current.strip():
                    return current.strip()
                break
        if isinstance(current, dict):
            for key in ("token", "accessToken", "authorization"):
                token = current.get(key)
                if isinstance(token, str) and token:
                    return token
            current = current.get("data") or current.get("result")
        else:
            break
    raise RuntimeError("login response did not contain a token")


def config_key(phone):
    digits = "".join(ch for ch in phone if ch.isdigit())
    return f"{DATA_KEY_PREFIX}_{digits}"


def load_config(phone, token):
    key = urllib.parse.quote(config_key(phone), safe="")
    return request_json(
        "GET",
        f"/mall_admin/ua/app/sys_config/get/other/value/config/{key}",
        token=token,
    )


def decode_ledger(value):
    current = value
    for _ in range(5):
        if current is None:
            return None
        if isinstance(current, str):
            text = current.strip()
            if not text or text == "null":
                return None
            if text.startswith(GZIP_PREFIX):
                text = gzip.decompress(
                    base64.b64decode(text[len(GZIP_PREFIX) :])
                ).decode("utf-8")
            current = json.loads(text)
            continue
        if isinstance(current, dict):
            if {"records", "items", "contacts"}.issubset(current.keys()):
                return current
            current = (
                current.get("paramValue")
                or current.get("value")
                or current.get("data")
                or current.get("config")
            )
            continue
        return None
    return None


def save_config(phone, token, value):
    request_json(
        "POST",
        "/mall_admin/p/sys_config/ua/other/save",
        token=token,
        body={
            "paramKey": config_key(phone),
            "paramValue": value,
            "remark": "拾花借记接口联调临时数据",
        },
    )


def first_signed(value):
    current = value
    for _ in range(5):
        if isinstance(current, list):
            current = current[0] if current else None
            continue
        if isinstance(current, dict):
            if current.get("preSignUrl") or current.get("preSignedUrl"):
                return current
            current = current.get("data") or current.get("list")
            continue
        break
    return {}


def upload_image(token):
    file_name = f"shjj-live-{int(time.time())}.png"
    query = urllib.parse.urlencode({"fileNames": file_name})
    raw = request_json(
        "GET",
        f"/mall_biz/ua/oss/get_batch_pre_sign_url?{query}",
        token=token,
    )
    signed = first_signed(raw)
    upload_url = signed.get("preSignUrl") or signed.get("preSignedUrl")
    if not upload_url:
        raise RuntimeError("pre-signed URL missing")
    object_name = signed.get("fileName") or file_name
    directory = str(signed.get("dir") or "").strip("/")
    remote_path = f"/{directory}/{object_name}" if directory else f"/{object_name}"
    remote_path = "/" + "/".join(p for p in remote_path.split("/") if p)
    with open("assets/branding/app_icon_master.png", "rb") as image:
        image_bytes = image.read()
    req = urllib.request.Request(
        upload_url,
        data=image_bytes,
        headers={"Content-Type": "image/png"},
        method="PUT",
    )
    with urllib.request.urlopen(req, timeout=60) as response:
        if response.status < 200 or response.status >= 300:
            raise RuntimeError(f"image upload failed HTTP {response.status}")
    request_json(
        "POST",
        "/mall_biz/attach_file/save_to_platform",
        token=token,
        body=[
            {
                "type": 1,
                "fileType": "png",
                "fileName": object_name,
                "filePath": remote_path,
                "fileSize": len(image_bytes),
            }
        ],
    )
    origin = urllib.parse.urlsplit(upload_url)
    image_url = urllib.parse.urlunsplit(
        (origin.scheme, origin.netloc, remote_path, "", "")
    )
    return image_url, remote_path


def build_snapshot(base, image_url):
    base = base or {}
    marker = str(int(time.time() * 1000))
    test_record = {
        "id": f"live-check-{marker}",
        "direction": "out",
        "kind": "item",
        "who": "联调测试联系人",
        "relation": "测试",
        "initial": "试",
        "avatarIndex": 0,
        "title": "联调测试物品",
        "meta": "借出 0 天",
        "amount": "实物",
        "state": "漂流中",
        "tone": "info",
        "amountCents": 0,
        "remainingAmountCents": 0,
        "settlementMode": "standard",
        "note": "接口联调临时记录",
        "occurredAt": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "dueAt": None,
        "itemId": "联调测试物品",
        "imagePaths": [image_url],
    }
    records = [
        test_record,
        *[
            item
            for item in base.get("records", [])
            if item.get("id") != test_record["id"]
        ],
    ]
    items = [
        {
            "name": "联调测试物品",
            "category": "其他",
            "state": "漂流中",
            "meta": "联调测试联系人",
            "artIndex": 6,
        },
        *[
            item
            for item in base.get("items", [])
            if item.get("name") != "联调测试物品"
        ],
    ]
    contacts = [
        {
            "name": "联调测试联系人",
            "relation": "测试",
            "initial": "试",
            "avatarIndex": 0,
            "subtitle": "1 笔未结清",
            "balance": "已两清",
            "tone": "muted",
        },
        *[
            item
            for item in base.get("contacts", [])
            if item.get("name") != "联调测试联系人"
        ],
    ]
    return {
        "version": 1,
        "savedAt": time.strftime("%Y-%m-%dT%H:%M:%S"),
        "records": records,
        "items": items,
        "contacts": contacts,
        "deleted": base.get("deleted", {}),
    }, test_record["id"]


def main():
    phone = os.environ.get("SHJJ_TEST_PHONE", "").strip()
    password = os.environ.get("SHJJ_TEST_PASSWORD", "")
    if not phone or not password:
        raise RuntimeError("missing credentials")
    token = ""
    changed = False
    original_value = "null"
    remote_path = None
    try:
        print("[1/5] password login")
        token = login(phone, password)
        if os.environ.get("SHJJ_VERIFY_ONLY") == "1":
            current = load_config(phone, token)
            ledger = decode_ledger(current)
            records = ledger.get("records", []) if ledger else []
            items = ledger.get("items", []) if ledger else []
            contacts = ledger.get("contacts", []) if ledger else []
            print("VERIFY_OK")
            print(f"cloud_value_is_null={current is None}")
            print(f"record_count={len(records)}")
            print(f"item_count={len(items)}")
            print(f"contact_count={len(contacts)}")
            print(
                "sample_data_present="
                f"{any(str(item.get('id', '')).startswith('sample-') for item in records)}"
            )
            print(
                "test_record_present="
                f"{any(str(item.get('id', '')).startswith('live-check-') for item in records)}"
            )
            print(
                "test_item_present="
                f"{any(item.get('name') == '联调测试物品' for item in items)}"
            )
            print(
                "test_contact_present="
                f"{any(item.get('name') == '联调测试联系人' for item in contacts)}"
            )
            return
        if os.environ.get("SHJJ_RESET_EMPTY") == "1":
            save_config(phone, token, "{}")
            print("RESET_OK")
            print("cloud_ledger=empty")
            return
        print("[2/5] load user detail")
        request_json(
            "GET",
            "/mall_user/user/ma/user_detail_info",
            token=token,
        )
        print("[3/5] load original cloud ledger and upload test image")
        original_config = load_config(phone, token)
        original_value = (
            original_config
            if isinstance(original_config, str)
            else json.dumps(original_config, ensure_ascii=False)
            if original_config is not None
            else "null"
        )
        base = decode_ledger(original_config)
        image_url, remote_path = upload_image(token)
        snapshot, record_id = build_snapshot(base, image_url)
        changed = True
        save_config(phone, token, json.dumps(snapshot, ensure_ascii=False))
        print("[4/5] restore through a fresh request context")
        restored = decode_ledger(load_config(phone, token))
        if restored is None:
            raise RuntimeError("fresh restore returned no ledger")
        record = next(
            (item for item in restored.get("records", []) if item.get("id") == record_id),
            None,
        )
        if record is None:
            raise RuntimeError("test record missing after restore")
        if record.get("imagePaths") != [image_url]:
            raise RuntimeError("restored image reference mismatch")
        if not any(item.get("name") == "联调测试物品" for item in restored.get("items", [])):
            raise RuntimeError("test item missing after restore")
        if not any(
            item.get("name") == "联调测试联系人"
            for item in restored.get("contacts", [])
        ):
            raise RuntimeError("test contact missing after restore")
        print("[5/5] download image from another client")
        status, _ = request("GET", image_url, timeout=60)
        if status != 200:
            raise RuntimeError(f"image download HTTP {status}")
        print("LIVE_CHECK_OK")
        print("login=ok")
        print("user_detail=ok")
        print("cloud_upload=ok")
        print("fresh_client_restore=ok")
        print("image_cross_client=HTTP 200")
    finally:
        if changed:
            try:
                save_config(phone, token, original_value)
                print("cleanup_config=restored_original_cloud_state")
            except Exception as error:
                print(f"cleanup_config_failed={error}")
                raise
            try:
                if remote_path:
                    request_json(
                        "POST",
                        "/mall_biz/attach_file/delete",
                        token=token,
                        body={"filePaths": [remote_path]},
                    )
                    print("cleanup_attachment=deleted")
            except Exception as error:
                print(f"cleanup_attachment_failed={error}")


if __name__ == "__main__":
    try:
        main()
    except Exception as error:
        print(f"LIVE_CHECK_FAILED {error}")
        raise SystemExit(1)
