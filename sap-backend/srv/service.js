const cds = require('@sap/cds');

const CERRADOS = ['Recibido', 'Rechazado'];
const UMBRAL_COMITE = 500000;
const UMBRAL_DIRECTOR = 150000;
const DIA_MS = 24 * 60 * 60 * 1000;

const eur = (n) => Number(n).toLocaleString('es-ES', { maximumFractionDigits: 0 }) + ' €';
const hoy = () => { const d = new Date(); d.setUTCHours(0, 0, 0, 0); return d; };
const diasEntre = (desde, hasta) => Math.round((new Date(hasta) - desde) / DIA_MS);

module.exports = class ComprasDefensa extends cds.ApplicationService {
  init() {
    const { PedidosCompra, PosicionesPedido, Proveedores, Programas, Materiales, Facturas, Reclamaciones } = this.entities;

    const leerPedido = async (id) => {
      const pedido = await SELECT.one.from(PedidosCompra).where({ ID: id });
      if (!pedido) return {};
      const proveedor = await SELECT.one.from(Proveedores).where({ ID: pedido.proveedor_ID });
      const programa = await SELECT.one.from(Programas).where({ ID: pedido.programa_ID });
      return { pedido, proveedor, programa };
    };

    // Reglas de la política POL-COMP-07 (ver documentos/Politica_Compras_Defensa.docx)
    const validarAprobacion = ({ pedido, proveedor }) => {
      if (!pedido) return { ok: false, mensaje: 'No existe ningún pedido con ese número en SAP.' };
      if (pedido.estado !== 'Pendiente aprobación')
        return { ok: false, mensaje: `El pedido ${pedido.ID} está en estado "${pedido.estado}". Solo se pueden aprobar o rechazar pedidos en estado "Pendiente aprobación".` };
      if (proveedor?.controlExport === 'ITAR')
        return {
          ok: false,
          mensaje: `Bloqueado por Control de Exportaciones: ${proveedor.nombre} suministra material sujeto a ITAR. Antes de aprobar se necesita la licencia DSP-5 validada por Trade Compliance (POL-COMP-07, apartado 5).`,
          siguientePaso: 'Solicitar validación a Trade Compliance (tradecompliance@empresa-demo.example) adjuntando el end-user statement.'
        };
      if (Number(pedido.importe) > UMBRAL_COMITE)
        return {
          ok: false,
          mensaje: `El importe (${eur(pedido.importe)}) supera ${eur(UMBRAL_COMITE)}: requiere aprobación del Comité de Compras (POL-COMP-07, apartado 3).`,
          siguientePaso: 'Incluir el pedido en el orden del día del próximo Comité de Compras (jueves).'
        };
      return { ok: true };
    };

    this.before('UPDATE', PedidosCompra, async (req) => {
      const nuevoEstado = req.data.estado;
      if (!nuevoEstado) return;
      const id = req.data.ID ?? req.params?.[0]?.ID ?? req.params?.[0];
      const ctx = await leerPedido(id);
      if (nuevoEstado === 'Aprobado') {
        const v = validarAprobacion(ctx);
        if (!v.ok) return req.reject(409, v.mensaje);
        req.data.fechaAprobacion = new Date().toISOString();
      }
      if (nuevoEstado === 'Rechazado') {
        const v = validarAprobacion({ ...ctx, proveedor: null, pedido: ctx.pedido && { ...ctx.pedido, importe: 0 } });
        if (!v.ok) return req.reject(409, v.mensaje);
        if (!req.data.comentarioAprobacion) return req.reject(400, 'Para rechazar un pedido indica el motivo en comentarioAprobacion.');
      }
    });

    this.on('aprobarPedido', async (req) => {
      const { pedido: id, comentario, aprobador } = req.data;
      const ctx = await leerPedido(id);
      const v = validarAprobacion(ctx);
      if (!v.ok) return { ok: false, pedido: id, estado: ctx.pedido?.estado ?? null, mensaje: v.mensaje, siguientePaso: v.siguientePaso ?? null };

      const nivel = Number(ctx.pedido.importe) > UMBRAL_DIRECTOR ? 'Director/a de Programa' : 'Responsable de Compras';
      await UPDATE(PedidosCompra, id).with({
        estado: 'Aprobado',
        aprobador: aprobador || req.user.id,
        comentarioAprobacion: comentario || 'Aprobado desde el agente de Copilot Studio',
        fechaAprobacion: new Date().toISOString(),
        semaforo: ctx.pedido.impactoHito ? 'Rojo' : 'Verde'
      });
      await UPDATE(Programas, ctx.programa.ID).with({ comprometido: { '+=': Number(ctx.pedido.importe) } });
      return {
        ok: true, pedido: id, estado: 'Aprobado',
        mensaje: `Pedido ${id} aprobado (${eur(ctx.pedido.importe)}, nivel ${nivel}). El compromiso del programa ${ctx.programa.nombre} se ha actualizado en SAP.`,
        siguientePaso: `SAP enviará el pedido a ${ctx.proveedor.nombre} (${ctx.proveedor.contacto}) en la próxima ejecución de salida de mensajes.`
      };
    });

    this.on('rechazarPedido', async (req) => {
      const { pedido: id, motivo, aprobador } = req.data;
      if (!motivo) return { ok: false, pedido: id, mensaje: 'Indica el motivo del rechazo.' };
      const ctx = await leerPedido(id);
      if (!ctx.pedido) return { ok: false, pedido: id, mensaje: 'No existe ningún pedido con ese número en SAP.' };
      if (ctx.pedido.estado !== 'Pendiente aprobación')
        return { ok: false, pedido: id, estado: ctx.pedido.estado, mensaje: `El pedido ${id} está en estado "${ctx.pedido.estado}" y no se puede rechazar.` };
      await UPDATE(PedidosCompra, id).with({
        estado: 'Rechazado', aprobador: aprobador || req.user.id,
        comentarioAprobacion: motivo, fechaAprobacion: new Date().toISOString(), semaforo: 'Verde'
      });
      return { ok: true, pedido: id, estado: 'Rechazado', mensaje: `Pedido ${id} rechazado. Motivo: ${motivo}`, siguientePaso: `Se notificará a ${ctx.pedido.solicitante}.` };
    });

    this.on('reclamarProveedor', async (req) => {
      const { pedido: id, mensaje, solicitante } = req.data;
      const ctx = await leerPedido(id);
      if (!ctx.pedido) return { ok: false, pedido: id, mensaje: 'No existe ningún pedido con ese número en SAP.' };
      if (CERRADOS.includes(ctx.pedido.estado) || ctx.pedido.estado === 'Pendiente aprobación')
        return { ok: false, pedido: id, estado: ctx.pedido.estado, mensaje: `No se puede reclamar un pedido en estado "${ctx.pedido.estado}".` };
      const texto = mensaje || `Solicitamos confirmación urgente de fecha de entrega del pedido ${id} (${ctx.pedido.descripcion}). Impacto en el hito "${ctx.programa.proximoHito}" del ${ctx.programa.fechaHito}.`;
      await INSERT.into(Reclamaciones).entries({
        ID: cds.utils.uuid(), pedido_ID: id, tipo: 'Reclamación', mensaje: texto,
        fecha: new Date().toISOString(), creadoPor: solicitante || req.user.id
      });
      return {
        ok: true, pedido: id, estado: ctx.pedido.estado,
        mensaje: `Reclamación registrada en SAP y enviada a ${ctx.proveedor.nombre} (${ctx.proveedor.contacto}).`,
        siguientePaso: 'El proveedor dispone de 48 horas para confirmar la nueva fecha (POL-COMP-07, apartado 6).'
      };
    });

    const nivelAprobacion = (p, prov) => {
      if (prov?.controlExport === 'ITAR') return 'Trade Compliance (ITAR) + Director/a de Programa';
      if (Number(p.importe) > UMBRAL_COMITE) return 'Comité de Compras';
      if (Number(p.importe) > UMBRAL_DIRECTOR) return 'Director/a de Programa';
      return 'Responsable de Compras';
    };

    this.on('detallePedido', async (req) => {
      const id = req.data.pedido;
      const { pedido: p, proveedor: prov, programa: prg } = await leerPedido(id);
      if (!p) return req.reject(404, `No existe el pedido ${id} en SAP.`);
      const pos = await SELECT.one.from(PosicionesPedido).where({ pedido_ID: id });
      const mat = pos && await SELECT.one.from(Materiales).where({ ID: pos.material_ID });
      const facturas = await SELECT.from(Facturas).where({ pedido_ID: id });
      const recl = await SELECT.one.from(Reclamaciones).where({ pedido_ID: id }).orderBy('fecha desc');
      return {
        pedido: p.ID, descripcion: p.descripcion, estado: p.estado, prioridad: p.prioridad, semaforo: p.semaforo,
        importe: p.importe, moneda: p.moneda, fechaPedido: p.fechaPedido, fechaEntregaPrevista: p.fechaEntregaPrevista,
        fechaEntregaEstimada: p.fechaEntregaEstimada, diasRetraso: p.diasRetraso, impactoHito: p.impactoHito,
        solicitante: p.solicitante, aprobador: p.aprobador, comentarioAprobacion: p.comentarioAprobacion,
        programa: prg?.ID, nombrePrograma: prg?.nombre, hito: prg?.proximoHito, fechaHito: prg?.fechaHito,
        proveedor: prov?.nombre, paisProveedor: prov?.pais, ratingProveedor: prov?.rating, otdProveedor: prov?.otd,
        riesgoProveedor: prov?.riesgo, controlExport: prov?.controlExport, contactoProveedor: prov?.contacto,
        material: mat?.descripcion, numeroParte: mat?.numeroParte, criticidad: mat?.criticidad,
        cantidad: pos?.cantidad, precioUnitario: pos?.precioUnitario, stock: mat?.stock, stockSeguridad: mat?.stockSeguridad,
        facturas: facturas.length ? facturas.map(f => `${f.ID} (${eur(f.importe)}): ${f.estado}${f.motivoBloqueo ? ' - ' + f.motivoBloqueo : ''}`).join(' | ') : 'Sin facturas',
        ultimaReclamacion: recl ? `${recl.fecha.substring(0, 10)} - ${recl.mensaje}` : 'Sin reclamaciones',
        nivelAprobacion: nivelAprobacion(p, prov)
      };
    });

    this.on('pedidosPendientes', async () => {
      const pedidos = await SELECT.from(PedidosCompra).where({ estado: 'Pendiente aprobación' }).orderBy('importe desc');
      const proveedores = Object.fromEntries((await SELECT.from(Proveedores)).map(p => [p.ID, p]));
      return pedidos.map(p => ({
        pedido: p.ID, descripcion: p.descripcion, proveedor: proveedores[p.proveedor_ID]?.nombre, programa: p.programa_ID,
        importe: p.importe, prioridad: p.prioridad, solicitante: p.solicitante,
        controlExport: proveedores[p.proveedor_ID]?.controlExport, nivelAprobacion: nivelAprobacion(p, proveedores[p.proveedor_ID])
      }));
    });

    this.on('facturasBloqueadas', async () => {
      const facturas = await SELECT.from(Facturas).where({ estado: { like: 'Bloqueada%' } });
      const proveedores = Object.fromEntries((await SELECT.from(Proveedores)).map(p => [p.ID, p]));
      return facturas.map(f => ({
        factura: f.ID, pedido: f.pedido_ID, proveedor: proveedores[f.proveedor_ID]?.nombre, importe: f.importe,
        vencimiento: f.vencimiento, estado: f.estado, motivoBloqueo: f.motivoBloqueo
      }));
    });

    this.on('panelRiesgos', async () => {
      const pedidos = await SELECT.from(PedidosCompra).where({ semaforo: { '!=': 'Verde' }, estado: { 'not in': CERRADOS } });
      const programas = Object.fromEntries((await SELECT.from(Programas)).map(p => [p.ID, p]));
      const proveedores = Object.fromEntries((await SELECT.from(Proveedores)).map(p => [p.ID, p]));
      const orden = { Rojo: 0, Ambar: 1, Verde: 2 };
      return pedidos
        .map(p => ({
          pedido: p.ID, programa: p.programa_ID, nombrePrograma: programas[p.programa_ID]?.nombre,
          proveedor: proveedores[p.proveedor_ID]?.nombre, descripcion: p.descripcion, importe: p.importe,
          estado: p.estado, diasRetraso: p.diasRetraso, impactoHito: p.impactoHito, semaforo: p.semaforo,
          hito: programas[p.programa_ID]?.proximoHito, fechaHito: programas[p.programa_ID]?.fechaHito,
          fechaEntregaEstimada: p.fechaEntregaEstimada
        }))
        .sort((a, b) => orden[a.semaforo] - orden[b.semaforo] || b.diasRetraso - a.diasRetraso);
    });

    this.on('resumenPrograma', async (req) => {
      const prg = await SELECT.one.from(Programas).where({ ID: req.data.programa });
      if (!prg) return req.reject(404, `No existe el programa ${req.data.programa}. Programas válidos: PRG-LTR25, PRG-NGWS, PRG-SIRIO, PRG-ATMTWR, PRG-HALCON.`);
      const pedidos = await SELECT.from(PedidosCompra).where({ programa_ID: prg.ID });
      const abiertos = pedidos.filter(p => !CERRADOS.includes(p.estado));
      const retrasados = abiertos.filter(p => p.diasRetraso > 0);
      const pendientes = abiertos.filter(p => p.estado === 'Pendiente aprobación');
      const ids = pedidos.map(p => p.ID);
      const bloqueadas = ids.length ? await SELECT.from(Facturas).where({ pedido_ID: { in: ids }, estado: { like: 'Bloqueada%' } }) : [];
      const conImpacto = abiertos.filter(p => p.impactoHito);
      const semaforo = conImpacto.length ? 'Rojo' : (retrasados.length || pendientes.length ? 'Ambar' : 'Verde');
      const diagnostico = conImpacto.length
        ? `${conImpacto.length} pedido(s) ponen en riesgo el hito "${prg.proximoHito}": ${conImpacto.map(p => `${p.ID} (+${p.diasRetraso} días)`).join(', ')}.`
        : retrasados.length ? `Hay ${retrasados.length} pedido(s) con retraso, sin impacto directo en el próximo hito.` : 'Sin riesgos de suministro relevantes.';
      return {
        programa: prg.ID, nombre: prg.nombre, responsable: prg.responsable, proximoHito: prg.proximoHito, fechaHito: prg.fechaHito,
        diasHastaHito: diasEntre(hoy(), prg.fechaHito), presupuesto: prg.presupuesto, comprometido: prg.comprometido,
        porcentajeComprometido: Math.round(100 * prg.comprometido / prg.presupuesto),
        pedidosAbiertos: abiertos.length, pedidosRetrasados: retrasados.length, pedidosPendientesAprobacion: pendientes.length,
        importePendienteAprobacion: pendientes.reduce((s, p) => s + Number(p.importe), 0),
        facturasBloqueadas: bloqueadas.length, semaforo, diagnostico
      };
    });

    this.on('proveedorAlternativo', async (req) => {
      const { pedido: id } = req.data;
      const ctx = await leerPedido(id);
      if (!ctx.pedido) return req.reject(404, `No existe el pedido ${id}.`);
      const pos = await SELECT.one.from(PosicionesPedido).where({ pedido_ID: id });
      const mat = pos && await SELECT.one.from(Materiales).where({ ID: pos.material_ID });
      const alt = mat?.proveedorAlternativo_ID && await SELECT.one.from(Proveedores).where({ ID: mat.proveedorAlternativo_ID });
      const base = {
        pedido: id, material: mat ? `${mat.descripcion} (${mat.numeroParte})` : null,
        proveedorActual: ctx.proveedor.nombre, otdActual: ctx.proveedor.otd, leadTimeDias: mat?.leadTimeDias ?? null
      };
      if (!alt || alt.ID === ctx.proveedor.ID)
        return { ...base, hayAlternativa: false, recomendacion: 'No hay proveedor alternativo homologado para este material. Recomendación: reclamar al proveedor actual y escalar al responsable del programa.' };
      const cobertura = await SELECT.one.from(PedidosCompra).where({ proveedor_ID: alt.ID, programa_ID: ctx.pedido.programa_ID, estado: 'Pendiente aprobación' });
      const recomendacion = cobertura
        ? `${alt.nombre} (rating ${alt.rating}, OTD ${alt.otd} %) está homologado para este material. Ya existe el pedido de cobertura ${cobertura.ID} (${eur(cobertura.importe)}, entrega ${cobertura.fechaEntregaPrevista}) pendiente de aprobación: aprobarlo protege el hito.`
        : `${alt.nombre} (rating ${alt.rating}, OTD ${alt.otd} %) está homologado para este material. Recomendación: lanzar un pedido de cobertura parcial.`;
      return {
        ...base, proveedorAlternativo: alt.nombre, idProveedorAlternativo: alt.ID, otdAlternativo: alt.otd,
        ratingAlternativo: alt.rating, hayAlternativa: true, pedidoCobertura: cobertura?.ID ?? null, recomendacion
      };
    });

    return super.init();
  }
};
