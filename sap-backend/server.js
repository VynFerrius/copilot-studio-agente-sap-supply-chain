const cds = require('@sap/cds');

// Usuario técnico del agente: la contraseña llega por variable de entorno, nunca en el código
if (process.env.SAP_DEMO_PASSWORD) {
  cds.env.requires.auth.users = { copilot: { password: process.env.SAP_DEMO_PASSWORD, roles: [] } };
}

module.exports = cds.server;
