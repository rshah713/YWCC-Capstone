<cfscript>
    // Blocks current page from building if not authorized with a non-empty role
    if(!structKeyExists(session, "role")) {
        location(url="../signin.cfm", addToken=false); //relative url is relative to TEMPLATE, not the include location
    }
</cfscript>
