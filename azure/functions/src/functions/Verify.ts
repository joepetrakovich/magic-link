import { app, HttpRequest, HttpResponseInit, InvocationContext } from "@azure/functions";
import { magicCodeTableStorage, userTableStorage } from "../services/Storage.js";
import { createAccessToken, nowISOString } from "../services/Utils.js";
import { randomUUID } from "node:crypto";

export async function Verify(request: HttpRequest, context: InvocationContext): Promise<HttpResponseInit> {
    context.log(`Http function processed request for url "${request.url}"`);

    const data = await request.formData();

    let email = data.get('email') as string;
    let code = data.get('code') as string;
    email = email.toLowerCase();
    code = code.toLowerCase();

    const [validCode] = await magicCodeTableStorage.query(`PartitionKey eq '${email}' and RowKey eq '${code}' and validUntil ge datetime'${nowISOString()}'`);
    if (!validCode) {
        return { 
            status: 401,
            jsonBody: { message: "invalid code", error: "invalid_code" } 
        };
    }

    await magicCodeTableStorage.deleteEntity(validCode);

    let [user] = await userTableStorage.query(`PartitionKey eq '${email}'`);
    if (!user) {
         const id = randomUUID();
         await userTableStorage.createEntity(email, id, { email, id, created: new Date() });
         user = await userTableStorage.getEntity(email, id);
    }

    const token = await createAccessToken(user);

    return { jsonBody: { message: "ok", token } };
};

app.http('verify', {
    methods: ['POST'],
    authLevel: 'anonymous',
    handler: Verify
});
