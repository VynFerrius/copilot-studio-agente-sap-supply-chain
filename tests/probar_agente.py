"""Prueba de extremo a extremo del agente publicado con el cliente oficial de Copilot Studio.

Uso:  python probar_agente.py
Variables de entorno: TEST_APP_CLIENT_ID (obligatoria), TENANT_ID, ENVIRONMENT_ID, AGENT_SCHEMA, TOKEN_CACHE
La primera vez pide iniciar sesión con un código de dispositivo; después reutiliza la caché.
Recorre el guion de la demo en una conversación y comprueba que cada paso muestra la tarjeta esperada.
"""
import asyncio
import json
import os
import sys
import time
from pathlib import Path

import msal
from microsoft_agents.copilotstudio.client import ConnectionSettings, CopilotClient

CLIENT_ID = os.environ["TEST_APP_CLIENT_ID"]
TENANT_ID = os.environ["TENANT_ID"]
ENVIRONMENT_ID = os.environ["ENVIRONMENT_ID"]
AGENT_SCHEMA = os.environ.get("AGENT_SCHEMA", "new_centinelaSap")
CACHE = Path(os.environ.get("TOKEN_CACHE", Path(__file__).with_name(".token_cache.json")))
SCOPES = ["https://api.powerplatform.com/CopilotStudio.Copilots.Invoke"]

PASOS = [
    ("¿Qué me debería preocupar hoy?", ["PANEL DE RIESGOS", "4500018231", "4500018188"]),
    ("Enséñame el detalle del pedido 4500018231", ["PEDIDO SAP 4500018231", "Microondas Avanzadas"]),
    ("Busca un proveedor alternativo para el pedido 4500018231", ["PLAN B", "Iberia Microwave", "4500018245"]),
    ("Quiero aprobar el pedido 4500018245", ["CONFIRMAR APROBACIÓN", "4500018245"]),
    ("Sí, confirmo: aprueba el pedido 4500018245", ["Hecho en SAP", "4500018245"]),
    ("Quiero aprobar el pedido 4500018252", ["CONFIRMAR APROBACIÓN", "ITAR"]),
    ("Sí, confirmo: aprueba el pedido 4500018252", ["bloque", "DSP-5"]),
    ("¿Cómo va el Halcón?", ["Halcón", "RIESGO ALTO"]),
    ("Quiero reclamar al proveedor del pedido 4500018188", ["RECLAMACIÓN AL PROVEEDOR", "Northlink"]),
    ("Sí, envía la reclamación del pedido 4500018188", ["Hecho en SAP", "48 horas"]),
    ("¿Qué pedidos tengo pendientes de aprobar?", ["PENDIENTES DE APROBACIÓN", "4500018252"]),
    ("¿Qué facturas están bloqueadas?", ["FACTURAS BLOQUEADAS", "FV-2026-08841"]),
]


def token() -> str:
    cache = msal.SerializableTokenCache()
    if CACHE.exists():
        cache.deserialize(CACHE.read_text(encoding="utf-8"))
    app = msal.PublicClientApplication(CLIENT_ID, authority=f"https://login.microsoftonline.com/{TENANT_ID}", token_cache=cache)
    cuentas = app.get_accounts()
    res = app.acquire_token_silent(SCOPES, account=cuentas[0]) if cuentas else None
    if not res:
        flujo = app.initiate_device_flow(scopes=SCOPES)
        print(flujo["message"], flush=True)
        res = app.acquire_token_by_device_flow(flujo)
    if cache.has_state_changed:
        CACHE.write_text(cache.serialize(), encoding="utf-8")
    if "access_token" not in res:
        sys.exit(f"Error de token: {res.get('error_description')}")
    return res["access_token"]


def contenido(act) -> str:
    partes = [act.text or ""]
    for att in act.attachments or []:
        partes.append(json.dumps(att.content, ensure_ascii=False, default=str))
    return "\n".join(partes)


async def main():
    cliente = CopilotClient(ConnectionSettings(environment_id=ENVIRONMENT_ID, agent_identifier=AGENT_SCHEMA), token())
    conv, bienvenida = None, []
    async for act in cliente.start_conversation(True):
        conv = act.conversation.id if act.conversation else conv
        if act.type == "message":
            bienvenida.append(contenido(act))
    texto = "\n".join(bienvenida)
    resultados = [{"paso": "(inicio)", "ok": "SUPPLY CHAIN DEFENSA" in texto, "respuesta": texto}]
    print("✅" if resultados[0]["ok"] else "❌", "(inicio de conversación)", flush=True)

    for mensaje, esperado in PASOS:
        t0, textos, herramientas, tarjetas = time.time(), [], [], 0
        async for act in cliente.ask_question(mensaje, conv):
            if act.type == "message":
                textos.append(contenido(act))
                tarjetas += len(act.attachments or [])
            elif act.type == "event" and act.name == "DynamicPlanStepTriggered" and isinstance(act.value, dict):
                herramientas.append(act.value.get("taskDialogId", "").split(".")[-1])
        resp = "\n".join(textos)
        ok = all(e.lower() in resp.lower() for e in esperado)
        resultados.append({"paso": mensaje, "ok": ok, "esperado": esperado, "herramientas": herramientas,
                           "tarjetas": tarjetas, "latencia_s": round(time.time() - t0, 1), "respuesta": resp})
        print("✅" if ok else "❌", f"{mensaje}  [{tarjetas} tarjeta(s) · {', '.join(herramientas)} · {round(time.time() - t0)} s]", flush=True)

    Path(__file__).with_name("resultados.json").write_text(json.dumps(resultados, ensure_ascii=False, indent=2), encoding="utf-8")
    print(f"\n{sum(r['ok'] for r in resultados)}/{len(resultados)} pasos correctos")


if __name__ == "__main__":
    asyncio.run(main())
