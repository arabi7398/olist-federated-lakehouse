import json
import urllib.request
import urllib.parse
import os
import glob

PROM_URL = "http://localhost:9090/api/v1/query"

def check_prom_query(query: str) -> bool:
    """Returns True if the query returns data, False otherwise."""
    # Handle rate queries by mocking a small rate if needed, or just evaluating it directly
    # For instant queries, rate() over a range should return data if the series exists
    encoded = urllib.parse.quote(query)
    url = f"{PROM_URL}?query={encoded}"
    
    try:
        req = urllib.request.Request(url)
        with urllib.request.urlopen(req, timeout=5) as response:
            res = json.loads(response.read().decode('utf-8'))
            if res.get("status") == "success":
                # If result list has items, it returned data
                return len(res["data"]["result"]) > 0
            return False
    except Exception as e:
        # e.g. parsing errors from prometheus
        return False

def validate_dashboards(dashboard_dir: str):
    json_files = glob.glob(os.path.join(dashboard_dir, "*.json"))
    
    total_panels = 0
    blank_panels = 0
    
    print("="*60)
    print(" 📊 DASHBOARD PANEL VALIDATOR")
    print("="*60)
    
    for filepath in json_files:
        filename = os.path.basename(filepath)
        print(f"\n📁 Checking Dashboard: {filename}")
        
        with open(filepath, 'r', encoding='utf-8') as f:
            dash = json.load(f)
            
        panels = dash.get("panels", [])
        for p in panels:
            if p.get("type") == "row":
                continue
                
            title = p.get("title", "Unknown Panel")
            targets = p.get("targets", [])
            
            for t in targets:
                ds = t.get("datasource", {})
                if isinstance(ds, dict) and ds.get("uid") == "loki":
                    continue
                if isinstance(ds, dict) and ds.get("type") == "loki":
                    continue
                    
                expr = t.get("expr")
                if expr:
                    total_panels += 1
                    has_data = check_prom_query(expr)
                    
                    if has_data:
                        print(f"  [✅ PASS] {title}")
                        print(f"            Query: {expr}")
                    else:
                        print(f"  [❌ BLANK] {title}")
                        print(f"            Query: {expr}")
                        blank_panels += 1
                        
                        # Try to suggest if the base metric exists
                        base_metric = expr.split('{')[0].split('[')[0].replace("sum(rate(", "").replace("sum(", "").replace(")", "").strip()
                        if " " not in base_metric:
                            base_has_data = check_prom_query(base_metric)
                            if base_has_data:
                                print(f"            💡 Hint: The base metric '{base_metric}' EXISTS, but the full query failed (maybe rate[] window too small?).")
                            else:
                                print(f"            ⚠️  Hint: The base metric '{base_metric}' DOES NOT EXIST in Prometheus.")
                                
    print("\n" + "="*60)
    if blank_panels == 0:
        print(f"🎉 ALL {total_panels} PANELS ARE RECEIVING DATA!")
    else:
        print(f"⚠️  FOUND {blank_panels} BLANK PANELS OUT OF {total_panels} TOTAL.")
    print("="*60)

if __name__ == "__main__":
    validate_dashboards("monitoring/grafana/dashboards")
