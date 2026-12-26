import express from "express";

const app = express();
app.use(express.json());

app.get("/inicio", (_req, res) => {
    res.json({ok: true, message: "Hello from the backend!"});
});

const puerto = 3000;
app.listen(puerto, () => {
    console.log(`Servidor escuchando en http://localhost:${puerto}`);
});