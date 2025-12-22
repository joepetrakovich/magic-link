import { app, HttpRequest, HttpResponseInit, InvocationContext } from "@azure/functions";
import { randomBytes } from "node:crypto";
import { magicCodeTableStorage } from "../services/Storage.js";
import { fiveMinutesFromNow } from "../services/Utils.js";
import { sendEmail } from "../services/Mailer.js";

export async function Login(request: HttpRequest, context: InvocationContext): Promise<HttpResponseInit> {
    context.log(`Http function processed request for url "${request.url}"`);

    const data = await request.formData();

    let email = data.get('email') as string;
    email = email.toLowerCase();

     const code = Array.from({ length: 6 }, () => {
        const randomByte = randomBytes(1)[0];
        const randomValue = randomByte % 36;
        return randomValue.toString(36);
    }).join('').toLowerCase();                       

    await magicCodeTableStorage.upsertEntity(email, code, { validUntil: fiveMinutesFromNow() });

    let readableCode = code.toUpperCase();
    
    sendEmail(process.env["NOREPLY_EMAIL"],
             `Magic login code: ${readableCode}`, 
             `Your email login code is ${readableCode}.`, 
             { address: email, displayName: email }
    );

    return { jsonBody: { message: 'ok' } };
};

app.http('login', {
    methods: ['POST'],
    authLevel: 'anonymous',
    handler: Login
});
