import { EmailClient, EmailSendResponse } from "@azure/communication-email";

export interface Recipient { address: string; displayName: string };

export const sendEmail = async (from: string, subject: string, plainText: string, recipient: Recipient): Promise<EmailSendResponse> => {
    const client = new EmailClient( process.env["AZURE_COMMUNICATION_CONNECTION_STRING"] );
    const message = {
        senderAddress: from,
        content: { subject, plainText },
        recipients: { to: [ recipient ] }
    }

    const poller = await client.beginSend(message);
    const response = await poller.pollUntilDone();

    return response;
}