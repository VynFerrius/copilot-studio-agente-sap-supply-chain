namespace demo.scm;

entity Programas {
  key ID             : String(20);
      nombre         : String(120);
      cliente        : String(120);
      area           : String(40);
      responsable    : String(80);
      proximoHito    : String(160);
      fechaHito      : Date;
      presupuesto    : Decimal(15, 2);
      comprometido   : Decimal(15, 2);
      moneda         : String(3) default 'EUR';
      pedidos        : Association to many PedidosCompra on pedidos.programa = $self;
}

entity Proveedores {
  key ID              : String(20);
      nombre          : String(120);
      pais            : String(40);
      categoria       : String(60);
      rating          : String(1);
      otd             : Integer;      // On-Time Delivery %
      riesgo          : String(10);   // Bajo / Medio / Alto
      controlExport   : String(40);   // ITAR, EAR, UE Dual-Use, Ninguno
      certificaciones : String(120);
      contacto        : String(120);
}

entity Materiales {
  key ID                      : String(20);
      descripcion             : String(160);
      numeroParte             : String(40);
      criticidad              : String(10); // Crítica / Alta / Media
      stock                   : Integer;
      stockSeguridad          : Integer;
      unidad                  : String(5);
      leadTimeDias            : Integer;
      precioUnitario          : Decimal(15, 2);
      proveedorHabitual       : Association to Proveedores;
      proveedorAlternativo    : Association to Proveedores;
}

entity PedidosCompra {
  key ID                     : String(10);
      proveedor              : Association to Proveedores;
      programa               : Association to Programas;
      descripcion            : String(160);
      fechaPedido            : Date;
      fechaEntregaPrevista   : Date;
      fechaEntregaEstimada   : Date;
      diasRetraso            : Integer;
      impactoHito            : Boolean;
      semaforo               : String(6);  // Verde / Ambar / Rojo
      importe                : Decimal(15, 2);
      moneda                 : String(3) default 'EUR';
      estado                 : String(30);
      prioridad              : String(10);
      solicitante            : String(80);
      aprobador              : String(80);
      comentarioAprobacion   : String(500);
      fechaAprobacion        : Timestamp;
      posiciones             : Composition of many PosicionesPedido on posiciones.pedido = $self;
      facturas               : Association to many Facturas on facturas.pedido = $self;
      reclamaciones          : Association to many Reclamaciones on reclamaciones.pedido = $self;
}

entity PosicionesPedido {
  key pedido         : Association to PedidosCompra;
  key posicion       : Integer;
      material       : Association to Materiales;
      cantidad       : Integer;
      precioUnitario : Decimal(15, 2);
      importe        : Decimal(15, 2);
}

entity Facturas {
  key ID            : String(20);
      pedido        : Association to PedidosCompra;
      proveedor     : Association to Proveedores;
      fechaFactura  : Date;
      vencimiento   : Date;
      importe       : Decimal(15, 2);
      moneda        : String(3) default 'EUR';
      estado        : String(40);
      motivoBloqueo : String(300);
}

entity Reclamaciones {
  key ID        : UUID;
      pedido    : Association to PedidosCompra;
      tipo      : String(30);
      mensaje   : String(1000);
      fecha     : Timestamp;
      creadoPor : String(80);
}
