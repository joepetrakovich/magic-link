import { sign } from 'jsonwebtoken';
import ms = require('ms');

export const fiveMinutesFromNow = () => new Date(Date.now() + 5 * 60 * 1000).toISOString();
export const nowISOString = () => new Date().toISOString();
const JWT_EXPIRY = (process.env["JWT_EXPIRY"] || "7d") as ms.StringValue;

export async function createAccessToken(user: any) {  
    const payload = {
        email: user.email,
        id: user.id,
    };

    const token = sign(
        payload,
        process.env["JWT_SECRET"]!,
        { expiresIn: JWT_EXPIRY, algorithm: "HS256" }
    );
    
    return token;
}
