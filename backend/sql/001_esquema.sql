-- Esquema inicial del sistema de puntos

-- Datos de login de todas las personas (clientes y empleados)
CREATE TABLE usuarios (
  id_user             INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nombre_apellido            TEXT NOT NULL,
  usuario             TEXT NOT NULL UNIQUE CHECK (usuario ~ '^[a-z0-9._-]{3,30}$'),
  contrasenia_hash    TEXT NOT NULL,
  activo              BOOLEAN NOT NULL DEFAULT TRUE,
  debe_cambiar_clave  BOOLEAN NOT NULL DEFAULT FALSE,
  creado_en           TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE clientes (
  id_cliente           INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  codigo               TEXT NOT NULL UNIQUE CHECK (codigo ~ '^[0-9]{6}$'), -- Código aleatorio de 6 dígitos con el que el cajero ubica al cliente
  id_user              INTEGER NOT NULL UNIQUE REFERENCES usuarios (id_user),
  tel_cli              TEXT NOT NULL UNIQUE,
  mail_cli             TEXT NOT NULL,
  -- Cumpleaños: solo día y mes, sin año (los dos o ninguno)
  nac_dia              SMALLINT CHECK (nac_dia BETWEEN 1 AND 31),
  nac_mes              SMALLINT CHECK (nac_mes BETWEEN 1 AND 12),
  acepto_privacidad_en TIMESTAMPTZ NOT NULL,
  creado_en            TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK ((nac_dia IS NULL) = (nac_mes IS NULL))
);

CREATE TABLE empleados (
  id_empleado INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_user     INTEGER NOT NULL UNIQUE REFERENCES usuarios (id_user),
  permiso     TEXT NOT NULL CHECK (permiso IN ('cajero', 'admin'))
);

-- Cada producto de la carta da una cantidad fija de puntos
CREATE TABLE productos (
  id_prod         INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nom_prod        TEXT NOT NULL,
  ganancia_puntos INTEGER NOT NULL CHECK (ganancia_puntos >= 0),
  disponible      BOOLEAN NOT NULL DEFAULT FALSE
);

-- Lo que el cliente puede canjear con sus puntos (un producto solo o un combo).
-- Si fecha_vencimiento está vacía, la promoción no vence.
CREATE TABLE promociones (
  id_prom           INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  nom_prom          TEXT NOT NULL,
  descripcion       TEXT NOT NULL DEFAULT '',
  costo_puntos      INTEGER NOT NULL CHECK (costo_puntos > 0),
  disponible        BOOLEAN NOT NULL DEFAULT FALSE,
  fecha_vencimiento DATE
);

CREATE TABLE ventas (
  id_venta       INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_cliente     INTEGER NOT NULL REFERENCES clientes (id_cliente),
  id_empleado    INTEGER NOT NULL REFERENCES empleados (id_empleado),
  puntos_ganados INTEGER NOT NULL CHECK (puntos_ganados >= 0),
  anulada        BOOLEAN NOT NULL DEFAULT FALSE,
  fecha_venta    TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Qué productos tuvo cada venta. Se guarda cuántos puntos valía cada uno
-- en ese momento, para que cambiar el valor de un producto no altere el historial.
CREATE TABLE venta_items (
  id_venta_item    INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_venta         INTEGER NOT NULL REFERENCES ventas (id_venta),
  id_prod          INTEGER NOT NULL REFERENCES productos (id_prod),
  cantidad         INTEGER NOT NULL CHECK (cantidad > 0),
  puntos_unitarios INTEGER NOT NULL CHECK (puntos_unitarios >= 0)
);

-- Los vales. cod_canje es el código que se muestra; id_canje es el número interno.
-- id_empleado queda vacío hasta que un cajero lo canjea.
-- Un vale de regalo (cumpleaños) cuesta 0 puntos; uno comprado cuesta más de 0.
CREATE TABLE canjes (
  id_canje         INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  cod_canje        TEXT NOT NULL UNIQUE,
  id_cliente       INTEGER NOT NULL REFERENCES clientes (id_cliente),
  id_prom          INTEGER NOT NULL REFERENCES promociones (id_prom),
  id_empleado      INTEGER REFERENCES empleados (id_empleado),
  origen           TEXT NOT NULL DEFAULT 'compra' CHECK (origen IN ('compra', 'regalo')), -- Aca ver si conviene agregar algun otro ORIGEN
  puntos_gastados  INTEGER NOT NULL CHECK (puntos_gastados >= 0),
  estado           TEXT NOT NULL DEFAULT 'disponible'
                   CHECK (estado IN ('disponible', 'canjeado', 'vencido', 'anulado')), -- Aca ver si conviene agregar algun otro ESTADO
  fecha_compra     TIMESTAMPTZ NOT NULL DEFAULT now(),
  fecha_canjeado   TIMESTAMPTZ,
  fecha_venc       DATE,
  CHECK (origen = 'regalo' OR puntos_gastados > 0)
);

-- Cada vez que cambian los puntos de un cliente se agrega una fila (nunca se edita ni se borra)
CREATE TABLE movimientos_puntos (
  id_movimiento INTEGER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  id_cliente    INTEGER NOT NULL REFERENCES clientes (id_cliente),
  id_venta      INTEGER REFERENCES ventas (id_venta),
  id_canje      INTEGER REFERENCES canjes (id_canje),
  tipo          TEXT NOT NULL CHECK (tipo IN ('venta', 'canje', 'ajuste')),
  mov_puntos    INTEGER NOT NULL CHECK (mov_puntos <> 0),
  fecha_mov     TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (
    (tipo = 'venta'  AND id_venta IS NOT NULL AND id_canje IS NULL) OR
    (tipo = 'canje'  AND id_canje IS NOT NULL AND id_venta IS NULL) OR
    (tipo = 'ajuste' AND id_venta IS NULL AND id_canje IS NULL)
  )
);

-- El saldo no se guarda: se calcula sumando los movimientos
CREATE VIEW saldos AS
  SELECT id_cliente, SUM(mov_puntos) AS saldo
  FROM movimientos_puntos
  GROUP BY id_cliente;



-- Datos de ejemplo (después los cambia el admin) -----------------------------------------------------------------------------
INSERT INTO productos (nom_prod, ganancia_puntos) VALUES
  ('Café', 10),
  ('Medialuna', 5),
  ('Tostado', 15);

INSERT INTO promociones (nom_prom, descripcion, costo_puntos) VALUES
  ('Café gratis', 'Un café', 100),
  ('Medialuna gratis', 'Una medialuna', 50),
  ('Tostado gratis', 'Un tostado', 150);