using demo.scm as db from '../db/schema';

@path: '/odata/v4/compras'
@requires: 'authenticated-user'
service ComprasDefensa {

  entity Programas        as projection on db.Programas;
  entity Proveedores      as projection on db.Proveedores;
  entity Materiales       as projection on db.Materiales;
  entity PedidosCompra    as projection on db.PedidosCompra;
  entity PosicionesPedido as projection on db.PosicionesPedido;
  @readonly entity Facturas      as projection on db.Facturas;
  @readonly entity Reclamaciones as projection on db.Reclamaciones;

  type Resultado {
    ok          : Boolean;
    pedido      : String;
    estado      : String;
    mensaje     : String;
    siguientePaso : String;
  }

  type RiesgoPedido {
    pedido        : String;
    programa      : String;
    nombrePrograma: String;
    proveedor     : String;
    descripcion   : String;
    importe       : Decimal(15, 2);
    estado        : String;
    diasRetraso   : Integer;
    impactoHito   : Boolean;
    semaforo      : String;
    hito          : String;
    fechaHito     : Date;
    fechaEntregaEstimada : Date;
  }

  type ResumenPrograma {
    programa            : String;
    nombre              : String;
    responsable         : String;
    proximoHito         : String;
    fechaHito           : Date;
    diasHastaHito       : Integer;
    presupuesto         : Decimal(15, 2);
    comprometido        : Decimal(15, 2);
    porcentajeComprometido : Integer;
    pedidosAbiertos     : Integer;
    pedidosRetrasados   : Integer;
    pedidosPendientesAprobacion : Integer;
    importePendienteAprobacion  : Decimal(15, 2);
    facturasBloqueadas  : Integer;
    semaforo            : String;
    diagnostico         : String;
  }

  type Alternativa {
    pedido              : String;
    material            : String;
    proveedorActual     : String;
    otdActual           : Integer;
    proveedorAlternativo: String;
    idProveedorAlternativo : String;
    otdAlternativo      : Integer;
    ratingAlternativo   : String;
    leadTimeDias        : Integer;
    hayAlternativa      : Boolean;
    pedidoCobertura     : String;
    recomendacion       : String;
  }

  type DetallePedido {
    pedido               : String;
    descripcion          : String;
    estado               : String;
    prioridad            : String;
    semaforo             : String;
    importe              : Decimal(15, 2);
    moneda               : String;
    fechaPedido          : Date;
    fechaEntregaPrevista : Date;
    fechaEntregaEstimada : Date;
    diasRetraso          : Integer;
    impactoHito          : Boolean;
    solicitante          : String;
    aprobador            : String;
    comentarioAprobacion : String;
    programa             : String;
    nombrePrograma       : String;
    hito                 : String;
    fechaHito            : Date;
    proveedor            : String;
    paisProveedor        : String;
    ratingProveedor      : String;
    otdProveedor         : Integer;
    riesgoProveedor      : String;
    controlExport        : String;
    contactoProveedor    : String;
    material             : String;
    numeroParte          : String;
    criticidad           : String;
    cantidad             : Integer;
    precioUnitario       : Decimal(15, 2);
    stock                : Integer;
    stockSeguridad       : Integer;
    facturas             : String;
    ultimaReclamacion    : String;
    nivelAprobacion      : String;
  }

  type PendienteAprobacion {
    pedido        : String;
    descripcion   : String;
    proveedor     : String;
    programa      : String;
    importe       : Decimal(15, 2);
    prioridad     : String;
    solicitante   : String;
    controlExport : String;
    nivelAprobacion : String;
  }

  type FacturaBloqueada {
    factura       : String;
    pedido        : String;
    proveedor     : String;
    importe       : Decimal(15, 2);
    vencimiento   : Date;
    estado        : String;
    motivoBloqueo : String;
  }

  function panelRiesgos()                                  returns array of RiesgoPedido;
  function pedidosPendientes()                             returns array of PendienteAprobacion;
  function facturasBloqueadas()                            returns array of FacturaBloqueada;
  function resumenPrograma(programa : String)              returns ResumenPrograma;
  action   detallePedido(pedido : String)                  returns DetallePedido;
  action   proveedorAlternativo(pedido : String)           returns Alternativa;
  action   aprobarPedido(pedido : String, comentario : String, aprobador : String) returns Resultado;
  action   rechazarPedido(pedido : String, motivo : String, aprobador : String)    returns Resultado;
  action   reclamarProveedor(pedido : String, mensaje : String, solicitante : String) returns Resultado;
}
