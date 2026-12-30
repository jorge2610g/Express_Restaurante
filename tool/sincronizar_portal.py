#!/usr/bin/env python3
"""Trae a esta app las pantallas del portal web de comercios (jorge2610g/Expressdelivery).

La web y la app son el mismo portal: lo que se cambia allá se trae con este script y no
se edita a mano aquí.

    python3 -I tool/sincronizar_portal.py /ruta/a/Expressdelivery            # copia
    python3 -I tool/sincronizar_portal.py /ruta/a/Expressdelivery --revisar  # solo dice qué difiere

Propios de esta app (no se copian): main.dart, map_provider.dart, restaurant_web_tools.dart,
restaurant_print_link.dart, restaurant_location_provider.dart, restaurant_application_page.dart,
restaurant_alarm_player.dart, restaurant_apple_login.dart y restaurant_push.dart. Los sonidos se
copian a android/app/src/main/res/raw y se convierten con ffmpeg a ios/Runner/Sounds (.caf).
"""
import hashlib
import pathlib
import re
import subprocess
import sys

IGUALES = """
auth_apple_nonce business_hours core/runtime_channel core/session_closed_guard core/supabase_client design/express_skeleton
local_store_link restaurant_account_links restaurant_store_link
design/express_tokens design/passenger_palette friendly_app_error live_rows
marketplace_chat_attachments marketplace_merchant_catalogue marketplace_merchant_page
marketplace_merchant_payouts marketplace_merchant_settlements marketplace_settlement_cards merchant_noun merchant_order_courier money_format platform_support
restaurant_courier_live_map restaurant_courier_page restaurant_courier_profile
restaurant_image_upload_field restaurant_location_picker restaurant_password
restaurant_payments_page restaurant_portal_flags restaurant_portal_pages
restaurant_print_link_io restaurant_print_link_types restaurant_printer
restaurant_product_editor restaurant_order_alarm marketplace_order_chat restaurant_receipt restaurant_shell restaurant_ui
shipping_addresses_page shipping_controller shipping_data shipping_detail shipping_home_page
shipping_list_page shipping_new_page shipping_profile_page shipping_reports_page shipping_tracking shipping_widgets
""".split()

# Textos que en el teléfono dicen otra cosa.
CAMBIOS = {
    'restaurant_portal_pages': [("'Reporte descargado.'", "'Reporte copiado. Pégalo en una hoja de cálculo.'")],
    'shipping_reports_page': [("'Reporte descargado.'", "'Reporte copiado. Pégalo en una hoja de cálculo.'")],
}

# Del servicio de la app principal solo se traen las operaciones del comercio.
METODOS = """
userId runtimeChannel marketplaceMyMerchantAccess marketplaceMerchantOrders
marketplaceOrderDetail marketplaceOrderReleaseState marketplaceOrderSettlementView
marketplaceAcceptTransferOrder marketplaceSendOrderMessage marketplaceReviewTransfer
marketplaceSetOrderStatus marketplaceMerchantAcceptOrder marketplaceMerchantCancelOrder
marketplaceMerchantSetAutoAssign marketplaceOrderRefundView
marketplaceMerchantChangePayment marketplaceMerchantPaymentsGet marketplaceMerchantPaymentsSet
marketplaceMerchantBankAccountUpsert marketplaceMerchantBankAccountDelete
marketplaceMerchantSendBankAccount marketplaceMerchantQuickReplyUpsert
marketplaceMerchantQuickReplyDelete marketplaceMerchantMpStatus _merchantMpCall
marketplaceMerchantMpConnect marketplaceMerchantMpDisconnect marketplaceProductEditorSave
marketplaceProductEditorGroupUpsert marketplaceProductEditorGroupDelete
marketplaceProductEditorGroupsReorder marketplaceProductEditorSetRecommended marketplaceProductEditorGet
marketplaceDriverSettlementCheck
sendMessage supportMessages sendSupportMessage
""".split()


def metodo(texto, nombre):
    m = re.search(r'\n  [A-Z][\w<>, ?]*? (?:get )?' + nombre + r'\b(?=[\s(=])', texto)
    if not m:
        sys.exit(f'No está el método {nombre} en express_service.dart')
    j, nivel, comilla = m.end(), 0, None
    while True:
        c = texto[j]
        if comilla:
            if c == '\\':
                j += 1
            elif c == comilla:
                comilla = None
        elif texto[j:j + 2] == '//':
            j = texto.index('\n', j)
        elif c in '\'"':
            comilla = c
        elif c in '([{':
            nivel += 1
        elif c in ')]}':
            nivel -= 1
            if nivel == 0 and c == '}' and not re.match(r'\s*(\)|=>|async|\{)', texto[j + 1:]):
                return texto[m.start() + 1:j + 1]
        elif c == ';' and nivel == 0:
            return texto[m.start() + 1:j + 1]
        j += 1


def bloque(texto, inicio):
    i = texto.index(inicio)
    return texto[i:texto.index('\n}', i) + 2]


def servicio(origen):
    t = (origen / 'services/express_service.dart').read_text()
    return ("import 'package:supabase_flutter/supabase_flutter.dart';\n\n"
            "import '../core/runtime_channel.dart';\nimport '../core/supabase_client.dart';\n\n"
            "// Generado por tool/sincronizar_portal.py: solo las operaciones del comercio.\n"
            "// La autorización la decide Supabase (RPC y RLS), no esta app.\n\n"
            "Map<String, dynamic> _asRpcMap(dynamic row) =>\n"
            "    row is Map ? Map<String, dynamic>.from(row) : <String, dynamic>{};\n\n"
            + bloque(t, 'class MerchantMpException') + '\n\nclass ExpressService {\n'
            + '\n\n'.join(metodo(t, n) for n in METODOS) + '\n}\n')


def sonidos_ios(origen, ios, revisar):
    """Los mismos sonidos para iPhone, en .caf (la alarma y el aviso con la app cerrada).

    La conversión cambia según la versión de ffmpeg: se compara la huella del mp3 de origen.
    """
    carpeta = ios / 'Runner/Sounds'
    lista = carpeta / 'origen.sha256'
    antes = dict(reversed(l.split()) for l in lista.read_text().splitlines()) if lista.exists() else {}
    proyecto = ios / 'Runner.xcodeproj/project.pbxproj'
    proyecto = proyecto.read_text() if proyecto.exists() else ''
    ahora, distintos = {}, []
    for s in sorted(origen.glob('pedido_*.mp3')):
        caf = carpeta / f'{s.stem}.caf'
        ahora[s.name] = hashlib.sha256(s.read_bytes()).hexdigest()
        if not caf.exists() or antes.get(s.name) != ahora[s.name]:
            distintos.append(caf.name)
            print('difiere' if revisar else 'convertido', caf.name)
            if not revisar:
                carpeta.mkdir(parents=True, exist_ok=True)
                subprocess.run(['ffmpeg', '-v', 'error', '-y', '-i', str(s), '-map_metadata', '-1',
                                '-ac', '1', '-c:a', 'adpcm_ima_qt', str(caf)], check=True)
        if f'Sounds/{caf.name}' not in proyecto:
            print('AVISO: falta agregar', caf.name, 'al proyecto de Xcode (ios/Runner/Sounds)')
    if not revisar:
        lista.write_text(''.join(f'{h}  {n}\n' for n, h in ahora.items()))
    return distintos


def main():
    revisar = '--revisar' in sys.argv
    origen = pathlib.Path(sys.argv[1]) / 'lib'
    destino = pathlib.Path(__file__).resolve().parent.parent / 'lib'
    archivos = {}
    for n in IGUALES:
        t = (origen / f'{n}.dart').read_text()
        for antes, ahora in CAMBIOS.get(n, []):
            if antes not in t:
                sys.exit(f'{n}: ya no está {antes}')
            t = t.replace(antes, ahora)
        archivos[f'{n}.dart'] = t
    archivos['services/express_service.dart'] = servicio(origen)
    distintos = [n for n, t in archivos.items()
                 if not (destino / n).exists() or (destino / n).read_text() != t]
    for n in distintos:
        print('difiere' if revisar else 'copiado', n)
        if not revisar:
            (destino / n).parent.mkdir(parents=True, exist_ok=True)
            (destino / n).write_text(archivos[n])
    # Los sonidos de pedido: en Android van como recursos nativos, para que suenen también con la app cerrada.
    crudos = destino.parent / 'android/app/src/main/res/raw'
    for s in sorted((origen.parent / 'assets/sounds').glob('pedido_*.mp3')):
        d = crudos / s.name
        if not d.exists() or d.read_bytes() != s.read_bytes():
            distintos.append(s.name)
            print('difiere' if revisar else 'copiado', s.name)
            if not revisar:
                crudos.mkdir(parents=True, exist_ok=True)
                d.write_bytes(s.read_bytes())
    distintos += sonidos_ios(origen.parent / 'assets/sounds', destino.parent / 'ios', revisar)
    print(f'{len(archivos)} archivos revisados, {len(distintos)} distintos')
    sys.exit(1 if revisar and distintos else 0)


main()
