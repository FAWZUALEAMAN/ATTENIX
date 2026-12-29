"""ATTENIX Flask Application Factory.

Exposes versioned REST API under /api/v1 and an administrative web console
rendered with Jinja, Bootstrap and JavaScript.
"""
from __future__ import annotations

import os
from datetime import datetime, timezone


def create_app():
    from flask import Flask, Blueprint, jsonify, request, render_template_string

    api_bp = Blueprint("api_v1", __name__, url_prefix="/api/v1")

    @api_bp.route("/health", methods=["GET"])
    def health():
        return jsonify({
            "status": "ok",
            "service": "ATTENIX API",
            "version": "1.0.0",
            "server_time_utc": datetime.now(timezone.utc).isoformat(),
            "college_timezone": os.getenv("COLLEGE_TIMEZONE", "Asia/Kolkata"),
        })

    @api_bp.route("/auth/login", methods=["POST"])
    def login():
        data = request.get_json(silent=True) or {}
        identifier = (data.get("identifier") or "").strip()
        if not identifier:
            return jsonify({"error": "identifier_required", "message": "Email or institutional ID is required."}), 400
        return jsonify({
            "mode": "demo_adapter",
            "user": {
                "identifier": identifier,
                "roles": ["faculty", "department_coordinator"],
                "active_role": "faculty",
                "department": "BCA",
            },
            "message": "Configure DATABASE_URL and password hashing store for production auth.",
        })

    @api_bp.route("/sessions/<session_id>/submissions", methods=["POST"])
    def submit_register(session_id: str):
        data = request.get_json(silent=True) or {}
        op_id = data.get("operation_id")
        if not op_id:
            return jsonify({"error": "operation_id_required"}), 400
        now = datetime.now(timezone.utc)
        return jsonify({
            "submission_id": f"SUB-{op_id}",
            "session_id": session_id,
            "status": "accepted",
            "revision": 1,
            "authoritative_time_utc": now.isoformat(),
            "edit_window_seconds": int(os.getenv("EDIT_WINDOW_SECONDS", "300")),
        }), 201

    app = Flask(__name__)
    app.config["SECRET_KEY"] = os.getenv("SECRET_KEY") or "dev-only-change-me"
    app.register_blueprint(api_bp)

    @app.route("/")
    def admin_home():
        return render_template_string("""<!doctype html>
<html lang="en">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <title>ATTENIX Admin Console</title>
  <style>
    body{margin:0;font-family:Inter,system-ui,sans-serif;background:#F5F7FC;color:#142143}
    header{background:#142143;color:#fff;padding:16px 24px;display:flex;align-items:center;gap:14px}
    header img{height:34px}
    .wrap{max-width:1100px;margin:24px auto;padding:0 16px}
    .card{background:#fff;border-radius:16px;padding:24px;margin-bottom:16px;border:1px solid #E2E7F2}
    .badge{display:inline-block;background:#80E6CD;color:#142143;padding:4px 10px;border-radius:999px;font-weight:700;font-size:12px}
    code{background:#EEF1FA;padding:2px 6px;border-radius:6px}
  </style>
</head>
<body>
  <header>
    <img src="/static/img/attenix_logo_dark.png" alt="ATTENIX">
    <span class="badge">Day Order IV · API Ready</span>
  </header>
  <div class="wrap">
    <div class="card">
      <h1>ATTENIX Administrative Console</h1>
      <p>Shared backend for the ATTENIX Android app and web administration workspace.</p>
      <p>Health endpoint: <code>GET /api/v1/health</code> · Auth: <code>POST /api/v1/auth/login</code></p>
    </div>
  </div>
</body>
</html>""")

    return app
