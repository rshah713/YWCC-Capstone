<cfset name = "Andrew">
<cfset today = dateFormat(now(), "mmmm d, yyyy")>

<cfoutput>
    <h1>ColdFusion is working</h1>
    <p>Hello, #name#. Today is #today#.</p>
    <p>Counting to 5:</p>
    <ul>
        <cfloop from="1" to="5" index="i">
            <li>#i#</li>
        </cfloop>
    </ul>
    <p>ColdFusion version: #server.coldfusion.productversion#</p>
</cfoutput>
