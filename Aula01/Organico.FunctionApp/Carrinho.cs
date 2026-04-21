using System.Net;
using Microsoft.Azure.Functions.Worker;
using Microsoft.Azure.Functions.Worker.Http;
using Microsoft.Extensions.Logging;
using Newtonsoft.Json;
using Organico.Library;
using Organico.Library.Model;

namespace Organico.FunctionApp;

public class Carrinho
{
    private const string ContentTypeHeader = "Content-Type";
    private const string JsonContentType = "application/json; charset=utf-8";
    private readonly ILogger _logger;

    public Carrinho(ILoggerFactory loggerFactory)
    {
        _logger = loggerFactory.CreateLogger<Carrinho>();
    }

    [Function("Carrinho")]
    public async Task<HttpResponseData> Run(
        [HttpTrigger(AuthorizationLevel.Anonymous, "get", "post")] HttpRequestData req)
    {
        _logger.LogInformation("C# HTTP trigger function processed a request.");

        try
        {
            var cosmosClient = CarrinhoCosmosClient.Instance();

            if (req.Method == "GET")
            {
                var response = req.CreateResponse(HttpStatusCode.OK);
                response.Headers.Add(ContentTypeHeader, JsonContentType);

                var cart = await cosmosClient.Get();
                var items = cart?.Items ?? new List<CartItem>();
                await response.WriteStringAsync(JsonConvert.SerializeObject(items));

                return response;
            }

            if (req.Method == "POST")
            {
                var content = await new StreamReader(req.Body).ReadToEndAsync();
                var cartItem = JsonConvert.DeserializeObject<CartItem>(content);

                if (cartItem == null)
                {
                    return req.CreateResponse(HttpStatusCode.BadRequest);
                }

                var cart = await cosmosClient.Post(cartItem);
                var response = req.CreateResponse(HttpStatusCode.OK);
                response.Headers.Add(ContentTypeHeader, JsonContentType);
                await response.WriteStringAsync(JsonConvert.SerializeObject(cart.Items));

                return response;
            }

            return req.CreateResponse(HttpStatusCode.MethodNotAllowed);
        }
        catch (InvalidOperationException ex)
        {
            _logger.LogError(ex, "Cosmos DB configuration is missing or invalid.");

            var response = req.CreateResponse(HttpStatusCode.InternalServerError);
            response.Headers.Add(ContentTypeHeader, JsonContentType);
            await response.WriteStringAsync(JsonConvert.SerializeObject(new
            {
                error = ex.Message
            }));

            return response;
        }
        catch (Exception ex)
        {
            _logger.LogError(ex, "Unexpected error while processing Carrinho function.");

            var response = req.CreateResponse(HttpStatusCode.InternalServerError);
            response.Headers.Add(ContentTypeHeader, JsonContentType);
            await response.WriteStringAsync(JsonConvert.SerializeObject(new
            {
                error = ex.Message,
                type = ex.GetType().FullName
            }));

            return response;
        }
    }
}