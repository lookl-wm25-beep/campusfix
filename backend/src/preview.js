import express from 'express';
import { fileURLToPath } from 'node:url';
const root=fileURLToPath(new URL('../../build/web/',import.meta.url));
const app=express();
app.use(express.static(root));
app.get('*',(_req,res)=>res.sendFile('index.html',{root}));
const port=Number(process.env.PREVIEW_PORT || 5173);
app.listen(port,'127.0.0.1',()=>console.log(`CampusFix preview: http://localhost:${port}`));
