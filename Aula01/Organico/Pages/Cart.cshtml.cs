using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.RazorPages;
using Newtonsoft.Json;
using Organico.Library.Data;
using Organico.Library.Model;

namespace Organico.Pages;

public class CartModel : PageModel
{
    private readonly ILogger<CartModel> _logger;

    private readonly IConfiguration _configuration;

    public List<CartItem> CartItems { get; set; }

    public decimal TotalAmount => CartItems?.Sum(item => item.Total) ?? 0;

    public CartModel(ILogger<CartModel> logger, IConfiguration configuration)
    {
        _logger = logger;
        _configuration = configuration;
    }

   public async Task OnGet()
   {
       ECommerceData.Instance.SetConfiguration(_configuration);
       CartItems = await ECommerceData.Instance.GetCartItems();
   }


    public async Task<IActionResult> OnPostAsync()
    {
        if (Request.Form.Keys.Contains("addToCartSubmit"))
        {
            return Redirect("/addToCart");
        }

        if (Request.Form.Keys.Contains("checkoutSubmit"))
        {
            await ECommerceData.Instance.CheckOutAsync();
        }

        return Redirect("/cart");
    }
}
