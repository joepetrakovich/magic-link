import { TableClient } from "@azure/data-tables";

class AzureTableStorage {
    private tableClient: TableClient;

    constructor(tableName: string) {
        this.tableClient = TableClient.fromConnectionString(process.env["AzureWebJobsStorage"], tableName, { allowInsecureConnection: true })
    }


    async createEntity(partitionKey: string, rowKey: string, data?: any): Promise<any> {
        const entity = await this.tableClient.createEntity({ partitionKey, rowKey, ...data });
        return entity;
    }

    async upsertEntity(partitionKey: string, rowKey: string, data?: any): Promise<any> {
        const entity = await this.tableClient.upsertEntity({ partitionKey, rowKey, ...data });
        return entity;
    }

    async updateEntity(entity): Promise<any> {
        await this.tableClient.updateEntity(entity);
    }

    async getEntity(partitionKey: string, rowKey: string): Promise<any> {
        const entity = await this.tableClient.getEntity(partitionKey, rowKey);
        return entity;
    }

    async deleteEntity(entity: any): Promise<void> {
        await this.tableClient.deleteEntity(entity.partitionKey, entity.rowKey);
    }

    async query(filter: string): Promise<any[]> {
        const entities = [];
        for await (const entity of this.tableClient.listEntities({ queryOptions: { filter } })) {
            entities.push(entity);
        }
        return entities;
    }
}

export const magicCodeTableStorage = new AzureTableStorage("MagicCode");
export const userTableStorage = new AzureTableStorage("User");
