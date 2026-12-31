import {randomInt} from "crypto";
import {Router} from "express";
import argon2 from "argon2";
import {z} from "zod";
import {pool} from "./db.js";

const esquemaRegistro = z.object({
    nombreApellido: z.string().trim().min(2).max(100),
    usuario: z.string().trim().toLowerCase().regex(/^[a-z0-9._-]{3,30}$/, "Usuario inválido: de 3 a 30 letras, números, punto, guión o guión bajo"),
    telefono : z.string().trim().regex(/^[0-9+\s-]{8,20}$/, "Telefono invalido"),
    email: z.string().trim().toLowerCase().pipe(z.email()), 
    contrasenia: z.string().min(8).max(100),
    nacDia: z.number().int().min(1).max(31).optional(),
    nacMes: z.number().int().min(1).max(12).optional(),
    aceptaPrivacidad: z.literal(true)
})
.refine( 
    (data) => (data.nacDia === undefined) === (data.nacMes === undefined),
    {message : "El cumpleaños necesita día y mes"}
);

// Codigo para el cliente de 6 digitos, para que el cajero lo ubique
function generarCodigo(): string{
    return String(randomInt(100000, 1000000))
}

const INTENTOS_MAXIMOS = 5;

export const clientesRouter = Router();
clientesRouter.post("/registro", async (req, res) => {
    const datos = esquemaRegistro.safeParse(req.body);
    if(!datos.success) {
        res.status(400).json({
            error: "Datos invalidos", 
            detalle: datos.error.issues
        });
        return;
    }
    const {nombreApellido, usuario, telefono, email, contrasenia, nacDia, nacMes} = datos.data;
    const hash = await argon2.hash(contrasenia);

    const conexion = await pool.connect();
    try {
        for (let intento = 1; intento <= INTENTOS_MAXIMOS; intento++){
            try{
                await conexion.query("BEGIN");
                const u = await conexion.query(
                    `INSERT INTO usuarios 
                    (nombre_apellido, usuario, contrasenia_hash) 
                    VALUES ($1, $2, $3) 
                    RETURNING id_user`,
                    [nombreApellido, usuario, hash]
                );
                const c = await conexion.query(
                    `INSERT INTO clientes (codigo, id_user, tel_cli, mail_cli, nac_dia, nac_mes, acepto_privacidad_en)
                    VALUES ($1, $2, $3, $4, $5, $6, NOW())
                    RETURNING id_cliente, codigo`,
                    [generarCodigo(), u.rows[0].id_user, telefono, email, nacDia ?? null, nacMes ?? null]
                );
                await conexion.query("COMMIT");
                res.status(201).json({
                    cliente: {...c.rows[0], nombreApellido, usuario, telefono },
                });
                return;
            }
            catch (error:any) {
                await conexion.query("ROLLBACK");
                const duplicado = error.code === "23505";
                if(duplicado && error.constraint === "clientes_codigo_key"){
                    continue; // codigo ya existia, se prueba otro
                }
                if(duplicado){
                    res.status(409).json({
                        error: "Ya existe un cliente con ese usuario, telefono o email"
                    });
                    return;
                }
                throw error;
            }
        }
        throw new Error("No se pudo generar un codigo unico para el cliente despues de " + INTENTOS_MAXIMOS + " intentos");
    }
    finally {
        conexion.release();
    }
});